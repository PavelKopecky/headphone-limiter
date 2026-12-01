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

        /// The profile chosen or matched for the output, if any.
        var profile: HeadphoneProfile? {
            if case .limiting(let profile) = self { profile } else { nil }
        }

        /// The profile whose ceiling applies: the output's own, or Generic Headphones on an unknown output until the
        /// user says what it is.
        var cappingProfile: HeadphoneProfile? {
            switch self {
            case .limiting(let profile): profile
            case .unknown: .generic
            case .noDevice, .notLimited: nil
            }
        }
    }

    /// How many recently chosen profiles the dropdown offers besides the current one.
    static let maxRecentProfiles = 3
    /// The quietest level shown, in dB SPL: the bottom of the meter. Levels at or below it are silent, so a low volume
    /// never shows a one-digit or negative level.
    static let levelFloor = 40

    enum Zone: Equatable {
        /// At least 5 dB under the limit.
        case ok
        /// Within 5 dB of the limit.
        case loud
        /// Over the limit: possible only while limiting is off, or without a volume control.
        case over
    }

    /// What the hero shows. Audio is measured only while the popover is open, and only once capture works.
    enum Reading: Equatable {
        /// No profile, the volume all the way down, no signal, or a level at or below `levelFloor`.
        case silent
        case muted
        /// Measured level in dB SPL.
        case level(Int, Zone)
        /// The loudest the output can get at the current volume (a full-scale signal), in dB SPL: capture is not
        /// confirmed yet in this session.
        case bound(Int, Zone)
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
    /// Device volume, 0…1; nil when the device has no volume control.
    var volume: Double?
    /// Highest volume the limiter allows, 0…1; nil when not enforcing.
    var ceiling: Double?
    /// The volume is at the ceiling, or was pushed back to it in the last 2 s.
    var ceilingEngaged: Bool
    /// Incremented on every ceiling push, to key its animation.
    var ceilingPushCount: Int
    /// A profile applies, but the device volume cannot be set, so nothing can be enforced.
    var noVolumeControl: Bool
    var customProfiles: [HeadphoneProfile]
    /// Up to `maxRecentProfiles` recently chosen profiles, newest first, without the current one.
    var recentProfiles: [HeadphoneProfile]
    var opensAtLogin: Bool
    /// Output of this Mac's headphone jack, for the levels of Mac Headphone Jack profiles.
    var jack: JackVoltage

    /// Limiting is on for a profile, but nothing can be enforced.
    var needsAttention: Bool {
        enabled && mode.profile != nil && noVolumeControl
    }
}

/// What the menu bar item shows, derived from the snapshot.
enum MenuBarState: Equatable {
    case active
    /// Something needs the user: no volume control, or the cap is a guess (Generic Headphones, chosen or applied to an
    /// unknown output).
    case attention
    case disabled
    /// No output, or an output that is not limited.
    case inactive

    init(_ snapshot: DisplaySnapshot) {
        switch snapshot.mode {
        case .noDevice, .notLimited:
            self = .inactive
        case .unknown:
            self = snapshot.enabled ? .attention : .disabled
        case .limiting(let profile):
            self = !snapshot.enabled ? .disabled
                : snapshot.needsAttention || profile.id == HeadphoneProfile.generic.id ? .attention : .active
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
