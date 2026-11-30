import CoreAudio
import Foundation
import ServiceManagement
import os

private let log = Logger(subsystem: "local.headphonelimiter", category: "limiter")

/// Estimates the level at the ear for the profile of the current output and keeps it under that profile's limit:
/// a volume ceiling, enforced whenever the volume or the limit changes, plus a live backstop on the measured level.
/// It only ever lowers the volume. It does nothing until `start()`.
@MainActor
final class Limiter: LimiterActions {
    private enum TapState {
        /// Not wanted: no profile applies, nothing plays, or limiting is off while the popover is closed.
        case idle
        case starting
        case running(LoudnessTap)
        /// Retried when the popover opens, or when it is next wanted after a stop; `tapError` holds why.
        case failed
    }

    /// 10 × 100 ms ticks: the 1 s window the level is averaged over.
    private static let windowLength = 10
    private static let tickInterval = 0.1
    /// Output running this long (3 s) while the tap delivers exact zeros: the tap is restarted the first time, and
    /// capture is probably not allowed the second (`silenceOutlastedThreshold`).
    private static let silentTicksBeforeDenied = 30
    /// The menu bar level changes at most every 5 ticks (2 Hz).
    private static let menuBarLevelTicks = 5
    /// The furthest below its target that `setGain` steps when a driver rounds the volume up (dB).
    private static let maxRoundingStep = 2.0

    /// What the popover shows; published only when it changes, and only while the popover is open.
    private(set) lazy var display = ValueStore(makeSnapshot())
    /// What the menu bar item shows; its level changes at most twice a second.
    private(set) lazy var menuBar = ValueStore(MenuBarState(display.value))

    private let settings = Settings()
    private let jack: JackVoltage
    private let codeRequirement: String?

    private var device: OutputDevice?
    private var mode = DisplaySnapshot.Mode.noDevice
    /// The current profile's limit and calibration offset, as stored for it.
    private var limit = LimitPolicy.defaultLimit
    private var offset = 0
    private var recentProfiles: [HeadphoneProfile] = []
    /// Cached from the device and refreshed by its change notifications, so nothing polls Core Audio.
    private var gain: Double?
    private var volume: Double?
    private var isMuted = false
    private var isRunning = false
    private var ceilingScalarCache: (gain: Double, scalar: Double)?
    private var systemListeners: [PropertyListener] = []
    private var deviceListeners: [PropertyListener] = []

    private let tapQueue = DispatchQueue(label: "local.headphonelimiter.tap")
    private var tapState = TapState.idle
    /// Why the last tap failed to start. It stays through stops and retries (a pause, a restart) until a tap runs, so
    /// the tap error and its worst-case ceiling hold until measuring actually works.
    private var tapError: String?
    /// Incremented on every stop, so a start still in flight knows it is stale.
    private var generation = 0
    private var window = [Double](repeating: 0, count: windowLength)
    private var ticks = 0
    private var timer: Timer?
    /// Set by the first non-zero sample. Capture permission belongs to the process, so this is never reset.
    private var captureConfirmed = false
    /// Capture worked for code with this designated requirement in an earlier session. Consent belongs to it, so a
    /// silent tap then means silence (an app holding the output open), not a denial.
    private var capturedBefore = false
    private var silentTicks = 0
    private var restartedForSilence = false
    /// Stays set until capture is confirmed.
    private var probablyDenied = false

    private var reductionCount = 0
    private var ceilingPushCount = 0
    private let recentReduction = RecentFlag()
    private let recentPush = RecentFlag()

    private var popoverVisible = false
    private var opensAtLogin = false

    /// - Parameters:
    ///   - jack: the output of this Mac's headphone jack.
    ///   - codeRequirement: the running code's designated requirement, which System Audio Recording consent
    ///     belongs to.
    init(jack: JackVoltage, codeRequirement: String?) {
        self.jack = jack
        self.codeRequirement = codeRequirement
        capturedBefore = codeRequirement != nil && settings.captureConfirmedRequirement == codeRequirement
    }

    func start() {
        systemListeners = [
            PropertyListener(object: .system, address: propertyAddress(kAudioHardwarePropertyDefaultOutputDevice)) { [weak self] in
                self?.outputDeviceChanged()
            },
            // coreaudiod restarted: the tap and every device ID are gone.
            PropertyListener(object: .system, address: propertyAddress(kAudioHardwarePropertyServiceRestarted)) { [weak self] in
                self?.outputDeviceChanged()
            },
        ]
        opensAtLogin = SMAppService.mainApp.status == .enabled
        outputDeviceChanged()
    }

    /// Removes the listeners and tears the tap down. Waits at most a second: a start blocked on the permission prompt
    /// must not hang Quit, and the system removes the process's private tap and aggregate device when it exits anyway.
    func stop() {
        systemListeners = []
        deviceListeners = []
        stopTap()

        let tornDown = DispatchSemaphore(value: 0)
        tapQueue.async { tornDown.signal() }
        _ = tornDown.wait(timeout: .now() + 1)
    }

    // MARK: Actions

    func setEnabled(_ enabled: Bool) {
        settings.isEnabled = enabled
        updateMeasurement()
        update()
    }

    func setLimit(_ limit: Int) {
        guard let profile else { return }
        self.limit = limit.clamped(to: LimitPolicy.limitRange)
        settings.setLimit(self.limit, for: profile.id)
        update()
    }

    func setOffset(_ offset: Int) {
        guard let profile else { return }
        self.offset = offset.clamped(to: LimitPolicy.offsetRange)
        settings.setOffset(self.offset, for: profile.id)
        update()
    }

    func assign(_ profile: HeadphoneProfile?) {
        if let device {
            // Choosing what auto-match gives removes the stored choice, so the output follows auto-match again.
            let chosen: DisplaySnapshot.Mode = profile.map { .limiting($0) } ?? .notLimited
            let assignment: Settings.Assignment? = if chosen == automaticMode(for: device) {
                nil
            } else {
                profile.map { .profile(id: $0.id) } ?? .notLimited
            }
            settings.setAssignment(assignment, forDevice: device.uid)
        }
        if let profile { settings.noteRecent(profile.id) }
        profileChanged()
    }

    func saveCustomProfile(_ profile: HeadphoneProfile) {
        let previous = settings.customProfiles.first { $0.id == profile.id }
        settings.saveCustomProfile(profile)

        // Only profiles that need calibration apply the offset; clear it so it cannot come back unnoticed.
        if previous?.needsCalibration == true, !profile.needsCalibration {
            settings.setOffset(0, for: profile.id)
        }

        if previous == nil {
            assign(profile)
        } else {
            profileChanged()
        }
    }

    func deleteCustomProfile(id: String) {
        settings.deleteCustomProfile(id: id)
        profileChanged()
    }

    func setShowMenuBarLevel(_ show: Bool) {
        settings.showMenuBarLevel = show
        publish()
    }

    func setOpensAtLogin(_ open: Bool) {
        do {
            if open {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            log.error("Open at Login: \(error.localizedDescription, privacy: .public)")
        }
        // Turned off in System Settings before: only the user can allow it again, there.
        if open, SMAppService.mainApp.status == .requiresApproval {
            SMAppService.openSystemSettingsLoginItems()
        }
        opensAtLogin = SMAppService.mainApp.status == .enabled
        publish()
    }

    func popoverDidAppear() {
        popoverVisible = true
        // Also picked up here: Open at Login changed in System Settings.
        opensAtLogin = SMAppService.mainApp.status == .enabled

        // A tap created before capture was allowed stays silent, and the user may have just allowed it. A tap that
        // failed gets another try.
        switch tapState {
        case .running where !captureConfirmed, .failed: restartMeasurement()
        default: updateMeasurement()
        }
        publish()
    }

    func popoverDidDisappear() {
        popoverVisible = false
        updateMeasurement()
        publish()
    }

    // MARK: Output

    private var profile: HeadphoneProfile? { mode.profile }

    private var canSetVolume: Bool { device?.volumeControl?.isSettable ?? false }

    private func outputDeviceChanged() {
        device = OutputDevice.defaultOutput()
        deviceListeners = device.map(makeListeners(for:)) ?? []
        ceilingScalarCache = nil
        readVolume()
        isMuted = device?.isMuted() ?? false
        isRunning = device?.isRunningSomewhere() ?? false
        resolveMode()

        if let device {
            log.notice("""
                Output \(device.name, privacy: .private) uid=\(device.uid, privacy: .private(mask: .hash)) \
                kind=\(String(describing: device.kind), privacy: .public) product=\(device.productID ?? 0) \
                settable=\(self.canSetVolume) profile=\(self.profile?.id ?? "none", privacy: .public)
                """)
        } else {
            log.notice("No output device")
        }

        // The tap follows the default output's format, which may differ on the new device.
        restartMeasurement()
        update()
    }

    private func makeListeners(for device: OutputDevice) -> [PropertyListener] {
        func listen(
            _ selector: AudioObjectPropertySelector,
            scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal,
            element: AudioObjectPropertyElement = kAudioObjectPropertyElementMain,
            _ handler: @escaping @MainActor (Limiter) -> Void
        ) -> PropertyListener {
            PropertyListener(object: device.id, address: propertyAddress(selector, scope: scope, element: element)) { [weak self] in
                self.map(handler)
            }
        }

        let output = kAudioObjectPropertyScopeOutput
        var listeners = (device.volumeControl?.elements ?? []).map { element in
            listen(kAudioDevicePropertyVolumeScalar, scope: output, element: element) { $0.volumeChanged() }
        }
        if device.hasMute {
            listeners.append(listen(kAudioDevicePropertyMute, scope: output) { $0.muteChanged() })
        }
        if device.hasDataSource {
            // Switching between built-in speakers and the headphone jack changes what the output is.
            listeners.append(listen(kAudioDevicePropertyDataSource, scope: output) { $0.outputDeviceChanged() })
        }
        listeners.append(listen(kAudioDevicePropertyDeviceIsRunningSomewhere) { $0.runningChanged() })
        return listeners
    }

    private func volumeChanged() {
        readVolume()
        update()
    }

    private func muteChanged() {
        isMuted = device?.isMuted() ?? false
        publish()
    }

    private func runningChanged() {
        isRunning = device?.isRunningSomewhere() ?? false
        updateMeasurement()
        publish()
    }

    private func readVolume() {
        gain = device?.gainDecibels()
        volume = device?.volumeScalar()
    }

    /// Resolves the current output's mode, then everything that depends on its profile.
    private func profileChanged() {
        resolveMode()
        updateMeasurement()
        update()
    }

    private func resolveMode() {
        mode = device.map { device in
            switch settings.assignment(forDevice: device.uid) {
            case .notLimited:
                return .notLimited
            case .profile(let id):
                // A stored id that no longer resolves falls back to auto-match.
                return profile(id: id).map { .limiting($0) } ?? automaticMode(for: device)
            case nil:
                return automaticMode(for: device)
            }
        } ?? .noDevice

        let profile = profile
        limit = profile.map { settings.limit(for: $0.id) } ?? LimitPolicy.defaultLimit
        offset = profile.map { settings.offset(for: $0.id) } ?? 0
        recentProfiles = Array(
            settings.recentProfileIDs.lazy.filter { $0 != profile?.id }.compactMap(self.profile(id:))
                .prefix(DisplaySnapshot.maxRecentProfiles))
    }

    /// What an output is without a stored choice.
    private func automaticMode(for device: OutputDevice) -> DisplaySnapshot.Mode {
        switch device.kind {
        case .notHeadphones:
            return .notLimited
        case .headphoneJack:
            // Anything can be plugged in, and an IEM is 10–25 dB louder than a full-size headphone on the same jack.
            return .unknown(suggestion: nil)
        case .bluetooth where device.productID.map(HeadphoneProfile.speakerProductIDs.contains) ?? false:
            return .notLimited
        case .usb, .bluetooth:
            switch HeadphoneProfile.match(productID: device.productID, deviceName: device.name, in: HeadphoneProfile.catalog) {
            case .identified(let profile): return .limiting(profile)
            case .suggested(let profile): return .unknown(suggestion: profile)
            case .none: return .unknown(suggestion: nil)
            }
        }
    }

    private func profile(id: String) -> HeadphoneProfile? {
        HeadphoneProfile.catalog.first { $0.id == id } ?? settings.customProfiles.first { $0.id == id }
    }

    // MARK: Enforcement

    private var measuring: Bool { captureConfirmed && tapError == nil }

    /// The ceiling assumes a full-scale signal only once the measurement is known to be missing: the tap failed, or
    /// capture is probably not allowed. Until then it assumes loud music, so a launch, a new output with nothing
    /// playing, or the tap restart that follows a just-granted permission does not lower the volume.
    private var assumesWorstCase: Bool {
        tapError != nil || probablyDenied
    }

    private var maxGain: Double? {
        profile.map {
            LimitPolicy.maxGain(
                limit: limit, calibratedFullScale: $0.calibratedFullScale(offset: offset, jack: jack),
                worstCase: assumesWorstCase)
        }
    }

    /// Enforces the ceiling and publishes. Called on events that can change the volume or the ceiling, never per tick,
    /// so a driver that does not take a write is retried on its next change rather than continuously.
    private func update() {
        enforceCeiling()
        publish()
    }

    private func enforceCeiling() {
        guard settings.isEnabled, canSetVolume, let gain, let maxGain, gain > maxGain + LimitPolicy.tolerance else {
            return
        }

        let target = maxGain - LimitPolicy.ceilingMargin
        log.notice("Ceiling: gain \(gain, format: .fixed(precision: 1)) → \(target, format: .fixed(precision: 1)) dB")
        setGain(target)
        ceilingPushCount += 1
        recentPush.mark { [weak self] in self?.publish() }
    }

    private func applyBackstop() {
        guard settings.isEnabled, !isMuted, canSetVolume, let gain, let level = measuredLevel(),
              let target = LimitPolicy.backstopGain(level: level, gain: gain, limit: limit)
        else { return }

        log.notice("Backstop: \(level, format: .fixed(precision: 1)) dB, gain \(gain, format: .fixed(precision: 1)) → \(target, format: .fixed(precision: 1)) dB")
        setGain(target)
        reductionCount += 1
        recentReduction.mark { [weak self] in self?.publish() }
    }

    /// Lowers the volume to `target` dB. Drivers round to their own steps (Bluetooth has 128, many USB DACs 0.5–1 dB);
    /// when the result lands above the target, this steps further down so that the next change notification does not
    /// find the volume over the ceiling again.
    private func setGain(_ target: Double) {
        guard let device else { return }

        let initial = gain
        var step = 0.0
        while device.setGain(target - step) {
            readVolume()
            // Unchanged after a write: either the driver applies it later and its notification brings the result, or
            // it rounded back to the step it was on (see `LimitPolicy.ceilingMargin`).
            guard let gain, gain > target + LimitPolicy.tolerance, gain != initial, step < Self.maxRoundingStep else {
                return
            }
            step = step == 0 ? 0.25 : step * 2
        }
        log.error("Could not set the output volume")
        readVolume()
    }

    // MARK: Measurement

    /// Runs the tap only while its measurement is used and something plays; the ceiling needs no measurement.
    private func updateMeasurement() {
        let wanted = profile != nil && isRunning && (settings.isEnabled || popoverVisible)
        switch tapState {
        case .idle where wanted: startTap()
        case .starting, .running, .failed: if !wanted { stopTap() }
        case .idle: break
        }
    }

    private func restartMeasurement() {
        stopTap()
        updateMeasurement()
    }

    /// Starting runs off the main thread, because it blocks while the System Audio Recording prompt is open.
    private func startTap() {
        generation += 1
        let generation = generation
        tapState = .starting

        tapQueue.async { [weak self] in
            let tap = LoudnessTap()
            let error: String?
            do {
                // Ignores a stale tap's format notification that was already queued when it was stopped.
                try tap.start { [weak self] in
                    guard let self, self.generation == generation else { return }
                    restartMeasurement()
                }
                error = nil
            } catch let failure {
                error = failure.localizedDescription
            }
            DispatchQueue.main.async {
                MainActor.assumeIsolated { self?.tapStarted(tap, error: error, generation: generation) }
            }
        }
    }

    private func tapStarted(_ tap: LoudnessTap, error: String?, generation: Int) {
        guard generation == self.generation else {
            tapQueue.async { tap.stop() }
            return
        }

        if let error {
            tapState = .failed
            tapError = error
            log.error("Tap failed: \(error, privacy: .public)")
        } else {
            tapState = .running(tap)
            tapError = nil
            let timer = Timer(timeInterval: Self.tickInterval, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated { self?.tick() }
            }
            timer.tolerance = Self.tickInterval / 10
            // Common modes keep it running while a slider is dragged.
            RunLoop.main.add(timer, forMode: .common)
            self.timer = timer
        }
        // A failure drops the ceiling to the worst case.
        update()
    }

    private func stopTap() {
        generation += 1
        if case .running(let tap) = tapState {
            tapQueue.async { tap.stop() }
        }
        tapState = .idle
        timer?.invalidate()
        timer = nil
        window = Array(repeating: 0, count: Self.windowLength)
        silentTicks = 0
    }

    private func tick() {
        guard case .running(let tap) = tapState else { return }

        let block = tap.drain()
        ticks += 1
        window[ticks % Self.windowLength] = block.power

        if block.hasAudio {
            confirmCapture()
        } else if !captureConfirmed, isRunning {
            silentTicks += 1
            if silentTicks == Self.silentTicksBeforeDenied {
                silenceOutlastedThreshold()
            }
        }

        applyBackstop()
        publish(menuBarLevelDue: ticks % Self.menuBarLevelTicks == 0)
    }

    private func confirmCapture() {
        guard !captureConfirmed else { return }
        captureConfirmed = true
        probablyDenied = false
        settings.captureConfirmedRequirement = codeRequirement
        log.notice("Audio capture confirmed")
    }

    /// Called once per tap. A tap created while the permission prompt was open stays silent after Allow, so the first
    /// time, the tap is recreated. If it is still silent and capture never worked for this code, it is probably not
    /// allowed.
    private func silenceOutlastedThreshold() {
        if !restartedForSilence {
            restartedForSilence = true
            restartMeasurement()
        } else if !capturedBefore {
            probablyDenied = true
            log.notice("Output running, tap silent: capture probably not allowed")
            update()
        }
    }

    /// Mean signal over the window in dBFS, or nil when silent.
    private var signalLevel: Double? {
        let power = window.reduce(0, +) / Double(window.count)
        return power > LimitPolicy.silencePower ? 10 * log10(power) : nil
    }

    private func measuredLevel() -> Double? {
        guard measuring, let profile, let signalLevel else { return nil }
        return level(ofSignal: signalLevel, profile: profile)
    }

    /// Estimated dB SPL of a signal at the current volume; nil when the volume is all the way down.
    private func level(ofSignal dBFS: Double, profile: HeadphoneProfile) -> Double? {
        // Without a volume control, the output is at a fixed level.
        let gain = gain ?? 0
        guard gain.isFinite else { return nil }
        return profile.calibratedFullScale(offset: offset, jack: jack) + gain + dBFS
    }

    // MARK: Display

    private func publish(menuBarLevelDue: Bool = false) {
        let snapshot = makeSnapshot()
        // The closed popover's window lives on; updating it would re-render it for nobody. Opening it publishes.
        if popoverVisible { display.update(snapshot) }

        let state = MenuBarState(snapshot)
        let shown = menuBar.value
        // Only a level changing to another level waits for its 2 Hz turn.
        if menuBarLevelDue || state.variant != shown.variant || state.level.value == nil || shown.level.value == nil {
            menuBar.update(state)
        }
    }

    private func makeSnapshot() -> DisplaySnapshot {
        let ceiling = ceilingScalar()
        // Enforcement aims just under the ceiling, so landing there counts as being at it.
        let atCeiling = if let gain, let maxGain {
            gain >= maxGain - LimitPolicy.ceilingMargin - LimitPolicy.tolerance
        } else {
            false
        }

        return DisplaySnapshot(
            deviceUID: device?.uid,
            deviceName: device?.name,
            mode: mode,
            enabled: settings.isEnabled,
            limit: limit,
            offset: offset,
            reading: reading(),
            measurementIssue: tapError.map { .tapError($0) } ?? (probablyDenied ? .probablyDenied : nil),
            volume: volume.map(Self.quantised),
            ceiling: ceiling.map(Self.quantised),
            ceilingEngaged: ceiling != nil && (recentPush.isSet || atCeiling),
            reductionCount: reductionCount,
            ceilingPushCount: ceilingPushCount,
            noVolumeControl: profile != nil && !canSetVolume,
            customProfiles: settings.customProfiles,
            recentProfiles: recentProfiles,
            showMenuBarLevel: settings.showMenuBarLevel,
            opensAtLogin: opensAtLogin,
            jack: jack)
    }

    private func reading() -> DisplaySnapshot.Reading {
        if isMuted { return .muted }
        guard let profile else { return .silent }

        guard measuring else {
            guard let bound = displayed(level(ofSignal: 0, profile: profile)) else { return .silent }
            return .bound(bound)
        }

        guard let level = measuredLevel(), let rounded = displayed(level) else { return .silent }
        return .level(rounded, recentReduction.isSet ? .over : LimitPolicy.zone(level: level, limit: limit))
    }

    /// A level as the display rounds it, or nil at or below the display's floor.
    private func displayed(_ level: Double?) -> Int? {
        guard let level else { return nil }
        let rounded = Int(level.rounded())
        return rounded > DisplaySnapshot.levelFloor ? rounded : nil
    }

    /// The ceiling as a volume slider position; nil when nothing is enforced. Converting dB to a slider position asks
    /// the driver, so the result is kept until the ceiling moves.
    private func ceilingScalar() -> Double? {
        guard settings.isEnabled, canSetVolume, let device, let maxGain else { return nil }
        if let cache = ceilingScalarCache, cache.gain == maxGain { return cache.scalar }

        let scalar = device.volumeScalar(forGain: maxGain)
        ceilingScalarCache = (maxGain, scalar)
        return scalar
    }

    /// 0.5 %: finer than the gauge can show.
    private static let volumeGrain = 0.005

    private static func quantised(_ volume: Double) -> Double {
        (volume / volumeGrain).rounded() * volumeGrain
    }
}

/// A flag that stays set for 2 s after the last `mark`, e.g. to keep "over the limit" visible after a reduction.
@MainActor
private final class RecentFlag {
    private(set) var isSet = false
    private var expiry: Task<Void, Never>?

    /// Sets the flag; `onExpire` runs when it clears.
    func mark(onExpire: @escaping @MainActor () -> Void) {
        isSet = true
        expiry?.cancel()
        expiry = Task { [weak self] in
            try? await Task.sleep(for: .seconds(2))
            guard let self, !Task.isCancelled else { return }
            isSet = false
            onExpire()
        }
    }
}
