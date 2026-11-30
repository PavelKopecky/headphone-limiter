import Combine

/// Everything the popover shows, quantised to the display grain (1 dB for levels, 0.5 % for volume fractions)
/// so that it changes, and is published, only when the picture would change.
struct DisplaySnapshot: Equatable {
    /// What the current output is.
    enum Mode: Equatable {
        case noDevice
        /// A headphone-like output (jack, USB, Bluetooth) with no match and no stored choice.
        case unknown(suggestion: HeadphoneProfile?)
        /// Chosen as not headphones, or classified as speakers, HDMI, DisplayPort, AirPlay, virtual or aggregate.
        case notLimited
        case limiting(HeadphoneProfile)

        /// The profile being applied, if any.
        var profile: HeadphoneProfile? {
            if case .limiting(let profile) = self { profile } else { nil }
        }
    }

    /// How many recently chosen profiles the dropdown offers besides the current one.
    static let maxRecentProfiles = 3
    /// The quietest level shown, in dB SPL: the bottom of the meter. Readings at or below it are silent, so a quiet
    /// fade at a low volume never shows a one-digit or negative level.
    static let levelFloor = 40

    enum Zone: Equatable {
        /// At least 5 dB under the limit.
        case ok
        /// Within 5 dB of the limit.
        case loud
        /// Over the limit, or lowered by the backstop in the last 2 s.
        case over
    }

    /// Why audio cannot be measured. It holds whatever the reading shows, muted and silent included.
    enum MeasurementIssue: Equatable {
        /// The tap delivered exact digital silence for 3 s while the output played, again after a restart, and capture
        /// never worked for this code.
        case probablyDenied
        /// The tap could not start.
        case tapError(String)
    }

    enum Reading: Equatable {
        case silent
        case muted
        /// Measured level in dB SPL.
        case level(Int, Zone)
        /// The most a full-scale signal could reach at the current volume: capture is not confirmed yet in this
        /// session, or `measurementIssue` says why it cannot be.
        case bound(Int)

        /// Over the limit, or lowered by the backstop in the last 2 s.
        var isOver: Bool {
            if case .level(_, .over) = self { true } else { false }
        }
    }

    /// What needs the user on a limited output, in order of precedence: nothing can be enforced, then nothing can be
    /// measured.
    enum Attention: Equatable {
        case noVolumeControl
        case measurement(MeasurementIssue)
    }

    /// The output's Core Audio UID, which identifies it; nil with no output.
    var deviceUID: String?
    var deviceName: String?
    var mode: Mode
    var enabled: Bool
    /// Limit and calibration offset of the current profile, in whole dB.
    var limit: Int
    var offset: Int
    var reading: Reading
    var measurementIssue: MeasurementIssue?
    /// Device volume, 0…1; nil when the device has no volume control.
    var volume: Double?
    /// Highest volume the limiter allows, 0…1; nil when not enforcing.
    var ceiling: Double?
    /// The volume is at the ceiling, or was pushed back to it in the last 2 s.
    var ceilingEngaged: Bool
    /// Incremented on every backstop reduction and every ceiling push, to key animations.
    var reductionCount: Int
    var ceilingPushCount: Int
    /// A profile applies, but the device volume cannot be set, so nothing can be enforced.
    var noVolumeControl: Bool
    var customProfiles: [HeadphoneProfile]
    /// Up to `maxRecentProfiles` recently chosen profiles, newest first, without the current one.
    var recentProfiles: [HeadphoneProfile]
    var showMenuBarLevel: Bool
    var opensAtLogin: Bool
    /// Output of this Mac's headphone jack, for the levels of Mac Headphone Jack profiles.
    var jack: JackVoltage

    /// Nil unless limiting is on and a profile applies.
    var attention: Attention? {
        guard enabled, mode.profile != nil else { return nil }
        if noVolumeControl { return .noVolumeControl }
        return measurementIssue.map { .measurement($0) }
    }
}

/// What the menu bar item shows. Derived from the snapshot, with the level throttled by its publisher.
struct MenuBarState: Equatable {
    enum Variant: Equatable {
        case active
        /// Something needs the user: probably denied, tap error, no volume control, or an unknown output.
        case attention
        case disabled
        /// No output, or an output that is not limited.
        case inactive
    }

    /// The text beside the glyph. While an output is limited, its room is kept whether or not there is a level, so
    /// the item does not change width when playback pauses or the output mutes.
    enum Level: Equatable {
        /// The glyph alone: Show Level in Menu Bar is off, or no output is being limited.
        case none
        /// Room for a level, with no measurement to show.
        case blank
        case value(Int)

        var value: Int? {
            if case .value(let level) = self { level } else { nil }
        }
    }

    var variant: Variant
    var level: Level
}

extension MenuBarState {
    init(_ snapshot: DisplaySnapshot) {
        switch snapshot.mode {
        case .noDevice, .notLimited:
            variant = .inactive
        case .unknown:
            variant = .attention
        case .limiting:
            variant = !snapshot.enabled ? .disabled : snapshot.attention != nil ? .attention : .active
        }

        guard snapshot.showMenuBarLevel, snapshot.enabled, snapshot.mode.profile != nil else {
            level = .none
            return
        }
        if case .level(let level, _) = snapshot.reading {
            self.level = .value(level)
        } else {
            level = .blank
        }
    }
}

/// Holds a value for SwiftUI and publishes it only when it changes.
@MainActor
final class ValueStore<Value: Equatable>: ObservableObject {
    @Published private(set) var value: Value

    init(_ value: Value) {
        self.value = value
    }

    func update(_ newValue: Value) {
        if newValue != value { value = newValue }
    }
}
