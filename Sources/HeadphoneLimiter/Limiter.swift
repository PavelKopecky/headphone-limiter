import CoreAudio
import Foundation
import os

private let log = Logger(subsystem: "local.headphonelimiter", category: "limiter")

/// Estimates the level at the ear for the active headphone profile and lowers the output volume when it exceeds
/// that profile's limit. It only ever lowers volume; it never raises it back.
@MainActor
final class Limiter: ObservableObject {
    enum Mode: Equatable {
        /// Loudness is measured from the system mix.
        case measuring
        /// No audio capture: volume is capped as if the signal were a full-scale sine (0 dBFS).
        case worstCase(String)
    }

    static let limitRange: ClosedRange<Double> = 70...100
    static let offsetRange: ClosedRange<Double> = -15...15
    private static let windowBlocks = 10 // 10 × 100 ms = 1 s LAeq window
    private static let margin = 1.0      // dB below the limit to aim for when reducing
    private static let tolerance = 0.1   // dB over the limit ignored (volume steps are quantised)
    private static let silencePower = 1e-9 // −90 dBFS: below this the output counts as silent
    /// Short-term A-weighted level of loud, modern masters; sets the volume ceiling so they arrive at the limit.
    private static let loudMusicLevel = -6.0

    /// How the current output device is treated.
    enum Assignment: Equatable {
        /// Recognised as one of the known headphones.
        case automatic(HeadphoneProfile)
        /// The user chose a profile for this output (takes precedence over automatic recognition).
        case chosen(HeadphoneProfile)
        /// The user chose not to limit this output (e.g. speakers).
        case notLimited
        /// Not recognised and not yet chosen.
        case unknown
    }

    @Published private(set) var device: OutputDevice?
    @Published private(set) var assignment = Assignment.unknown
    @Published private(set) var mode: Mode = .worstCase("Starting…")
    @Published private(set) var signalDBFS: Double?
    @Published private(set) var gainDB: Double?
    /// Device volume slider position, 0…1.
    @Published private(set) var volumeFraction: Double?
    /// Highest slider position the limiter allows, 0…1, when limiting.
    @Published private(set) var maxVolumeFraction: Double?
    @Published private(set) var estimatedLevel: Double?
    @Published private(set) var lastReduction: String?

    @Published var isEnabled: Bool { didSet { defaults.set(isEnabled, forKey: "enabled") } }
    /// Maximum level per profile id, persisted as `limit.<id>`.
    @Published var limits: [String: Double] {
        didSet { limits.forEach { defaults.set($1, forKey: "limit.\($0)") } }
    }
    /// Calibration offset per profile id, persisted as `offset.<id>`.
    @Published var offsets: [String: Double] {
        didSet { offsets.forEach { defaults.set($1, forKey: "offset.\($0)") } }
    }
    @Published private(set) var customProfiles: [HeadphoneProfile]

    static let defaultLimit = 85.0

    private let defaults = UserDefaults.standard
    private var tap: LoudnessTap?
    private let tapQueue = DispatchQueue(label: "HeadphoneLimiter.tap-control")
    private var generation = 0
    private var isStarting = false
    private var permission = CapturePermission.unknown
    private var startedWithPermission = CapturePermission.unknown
    private var audioSeen = false
    private var tapError: String?
    private var blocks: [Double] = []
    private var deviceListener: PropertyListener?
    private var timer: Timer?
    private var ticks = 0

    init() {
        let stored = UserDefaults.standard
        stored.register(defaults: ["enabled": true])
        isEnabled = stored.bool(forKey: "enabled")
        let customProfiles = Self.loadCustomProfiles(from: stored)
        self.customProfiles = customProfiles
        let ids = (HeadphoneProfile.builtIns + customProfiles).map(\.id)
        limits = Dictionary(uniqueKeysWithValues: ids.map {
            ($0, stored.object(forKey: "limit.\($0)") as? Double ?? Self.defaultLimit)
        })
        offsets = Dictionary(uniqueKeysWithValues: ids.map { ($0, stored.double(forKey: "offset.\($0)")) })

        deviceListener = PropertyListener(
            object: .system, address: propertyAddress(kAudioHardwarePropertyDefaultOutputDevice)
        ) { [weak self] in
            MainActor.assumeIsolated { self?.outputDeviceChanged() }
        }
        outputDeviceChanged()

        timer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
    }

    /// The profile being enforced, if any.
    var profile: HeadphoneProfile? {
        switch assignment {
        case .automatic(let profile), .chosen(let profile): profile
        case .notLimited, .unknown: nil
        }
    }

    /// Remembers what the current output device is; nil means "don't limit it".
    func assign(_ profile: HeadphoneProfile?) {
        guard let device else { return }
        var stored = assignments
        stored[device.uid] = profile?.id ?? Self.notLimitedValue
        defaults.set(stored, forKey: Self.assignmentsKey)
        updateAssignment()
    }

    var allProfiles: [HeadphoneProfile] { HeadphoneProfile.builtIns + customProfiles }

    /// Adds or replaces a custom profile; a new one is assigned to the current output.
    func saveCustomProfile(_ profile: HeadphoneProfile) {
        if let index = customProfiles.firstIndex(where: { $0.id == profile.id }) {
            customProfiles[index] = profile
            storeCustomProfiles()
            updateAssignment()
        } else {
            customProfiles.append(profile)
            limits[profile.id] = Self.defaultLimit
            offsets[profile.id] = 0
            storeCustomProfiles()
            assign(profile)
        }
    }

    /// Removes a custom profile with its settings; outputs it was assigned to show the picker again.
    func deleteCustomProfile(id: String) {
        customProfiles.removeAll { $0.id == id }
        storeCustomProfiles()
        limits[id] = nil
        offsets[id] = nil
        defaults.removeObject(forKey: "limit.\(id)")
        defaults.removeObject(forKey: "offset.\(id)")
        defaults.set(assignments.filter { $0.value != id }, forKey: Self.assignmentsKey)
        updateAssignment()
    }

    private static let assignmentsKey = "assignments"
    private static let customProfilesKey = "customProfiles"

    private static func loadCustomProfiles(from defaults: UserDefaults) -> [HeadphoneProfile] {
        guard let data = defaults.data(forKey: customProfilesKey) else { return [] }
        do {
            return try JSONDecoder().decode([HeadphoneProfile].self, from: data)
        } catch {
            log.error("Ignoring unreadable custom profiles: \(String(describing: error), privacy: .public)")
            return []
        }
    }

    private func storeCustomProfiles() {
        defaults.set(try? JSONEncoder().encode(customProfiles), forKey: Self.customProfilesKey)
    }
    private static let notLimitedValue = "none"

    private var assignments: [String: String] {
        defaults.dictionary(forKey: Self.assignmentsKey) as? [String: String] ?? [:]
    }

    private func updateAssignment() {
        guard let device else {
            assignment = .unknown
            return
        }

        let stored = assignments[device.uid]
        if stored == Self.notLimitedValue {
            assignment = .notLimited
        } else if let chosen = allProfiles.first(where: { $0.id == stored }) {
            assignment = .chosen(chosen)
        } else if let profile = HeadphoneProfile.matching(device) {
            assignment = .automatic(profile)
        } else {
            assignment = .unknown
        }
    }

    private func outputDeviceChanged() {
        device = OutputDevice.defaultOutput()
        updateAssignment()
        lastReduction = nil
        log.notice("Output: \(self.device?.name ?? "none", privacy: .public) uid=\(self.device?.uid ?? "", privacy: .public) model=\(self.device?.modelUID ?? "", privacy: .public) dB-volume=\(self.device?.reportsDecibels ?? false) profile=\(self.profile?.id ?? "none", privacy: .public)")
        restartMeasurement()
    }

    /// (Re)creates the tap. Restarted on device changes so the tap follows the new device's sample rate, and when
    /// permission is granted after launch. Starting runs off the main thread because macOS blocks it while the
    /// audio-capture permission prompt is open.
    private func restartMeasurement() {
        generation += 1
        let generation = generation
        let oldTap = tap
        tap = nil
        blocks = []
        audioSeen = false
        tapError = nil
        isStarting = true
        permission = CapturePermission.current
        mode = currentMode

        tapQueue.async { [weak self] in
            oldTap?.stop()
            let newTap = LoudnessTap()
            let result = Result { try newTap.start() }
            DispatchQueue.main.async {
                MainActor.assumeIsolated { self?.tapStarted(newTap, result: result, generation: generation) }
            }
        }
    }

    private func tapStarted(_ newTap: LoudnessTap, result: Result<Void, Error>, generation: Int) {
        guard generation == self.generation else {
            tapQueue.async { newTap.stop() }
            return
        }
        isStarting = false

        switch result {
        case .success:
            tap = newTap
            startedWithPermission = CapturePermission.current
            permission = startedWithPermission
            mode = currentMode
            log.notice("Measurement started, permission=\(String(describing: self.permission), privacy: .public)")
        case .failure(let error):
            tapError = "Audio tap unavailable (\(error))"
            mode = currentMode
            log.error("Tap failed: \(String(describing: error), privacy: .public)")
        }
    }

    /// Measures only when capture is known to work: permission granted, or real (non-zero) audio arrived.
    /// Until then the volume is capped for a worst-case full-scale signal.
    private var currentMode: Mode {
        if let tapError { return .worstCase(tapError) }
        if permission == .denied { return .worstCase("Audio capture permission denied") }
        if permission == .granted || audioSeen { return .measuring }
        return .worstCase("No audio measured yet")
    }

    private func tick() {
        ticks += 1

        if let tap {
            let (block, hasAudio, callbacks) = tap.drain()
            if hasAudio && !audioSeen {
                audioSeen = true
                log.notice("First non-silent audio received from tap")
            }
            blocks.append(block.map { pow(10, $0 / 10) } ?? 0)
            if blocks.count > Self.windowBlocks { blocks.removeFirst(blocks.count - Self.windowBlocks) }
            if ticks % 10 == 0 {
                log.info("Tap: \(callbacks) callbacks/100ms, block \(block ?? -999, format: .fixed(precision: 1)) dBFS")
            }
        }

        // Pick up a permission change after launch; a tap created before access was granted stays silent.
        if ticks % 20 == 0, !isStarting {
            permission = CapturePermission.current
            if permission == .granted, startedWithPermission != .granted, !audioSeen {
                restartMeasurement()
                return
            }
        }
        mode = currentMode

        let meanPower = blocks.isEmpty ? 0 : blocks.reduce(0, +) / Double(blocks.count)
        signalDBFS = mode == .measuring && meanPower > Self.silencePower ? 10 * log10(meanPower) : nil
        volumeFraction = device?.volumeScalar.map(Double.init)

        guard let device, let profile else {
            gainDB = nil
            estimatedLevel = nil
            maxVolumeFraction = nil
            return
        }

        let calibratedFullScale = profile.fullScaleLevel + (offsets[profile.id] ?? 0)
        let limit = limits[profile.id] ?? Self.defaultLimit

        // Volume ceiling, like the iPhone: the gain at which loud music reaches the limit, or, while nothing can be
        // measured, at which a full-scale signal would. Live measurement below still catches anything louder.
        let maxGain = limit - calibratedFullScale - (mode == .measuring ? Self.loudMusicLevel : 0)
        maxVolumeFraction = isEnabled ? device.volumeScalar(forGain: maxGain) : nil

        guard var gain = device.gainDecibels, gain.isFinite, !device.isMuted else {
            gainDB = device.gainDecibels
            estimatedLevel = nil
            return
        }

        if isEnabled, gain > maxGain + Self.tolerance {
            lower(device, from: gain, to: maxGain, message: String(format: "Held at the maximum volume for %.0f dB", limit))
            gain = maxGain
        }
        gainDB = gain

        switch mode {
        case .measuring:
            estimatedLevel = signalDBFS.map { calibratedFullScale + gain + $0 }
            if ticks % 10 == 0, let estimatedLevel {
                log.info("Estimate \(estimatedLevel, format: .fixed(precision: 1)) dB (signal \(self.signalDBFS ?? -999, format: .fixed(precision: 1)) dBFS, gain \(gain, format: .fixed(precision: 1)) dB)")
            }
            if isEnabled, let estimatedLevel, estimatedLevel > limit + Self.tolerance {
                let target = gain - (estimatedLevel - limit + Self.margin)
                lower(device, from: gain, to: target, message: String(format: "Lowered %.1f dB for a loud passage", gain - target))
            }
        case .worstCase:
            estimatedLevel = calibratedFullScale + gain // what a full-scale sine would reach
        }
    }

    private func lower(_ device: OutputDevice, from gain: Double, to target: Double, message: String) {
        device.setGainDecibels(target)
        lastReduction = message
        log.notice("\(message, privacy: .public): gain \(gain, format: .fixed(precision: 1)) → \(target, format: .fixed(precision: 1)) dB, now reads \(device.gainDecibels ?? .nan, format: .fixed(precision: 1)) dB")
    }
}
