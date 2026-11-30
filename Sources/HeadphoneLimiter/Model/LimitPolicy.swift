/// The enforcement rules, as pure functions of explicit inputs.
enum LimitPolicy {
    static let limitRange = 70...100
    static let offsetRange = -15...15
    static let defaultLimit = 85

    /// dB over a target that is ignored (volume steps are quantised).
    static let tolerance = 0.1
    /// dB below the ceiling that enforcement aims for. A driver that rounds to its nearest step then lands under the
    /// ceiling rather than back on the step above it: always for steps up to 0.5 dB (Bluetooth ≈ 0.45 dB), and at
    /// most 0.25 dB over it for 1 dB steps.
    static let ceilingMargin = 0.25
    /// dB below the limit the backstop aims for when it lowers the volume.
    private static let margin = 1.0
    /// Short-term A-weighted level of loud, modern masters (dBFS); sets the volume ceiling so they arrive at the limit.
    private static let loudMusicLevel = -6.0
    /// Mean power below −90 dBFS counts as silence.
    static let silencePower = 1e-9

    /// Volume ceiling, like the iPhone: the highest device gain (dB) at which loud music reaches the limit, or, while
    /// nothing can be measured, at which a full-scale signal would.
    static func maxGain(limit: Int, calibratedFullScale: Double, worstCase: Bool) -> Double {
        Double(limit) - calibratedFullScale - (worstCase ? 0 : loudMusicLevel)
    }

    /// The gain the backstop lowers to when the measured level is over the limit, or nil when it is not.
    static func backstopGain(level: Double, gain: Double, limit: Int) -> Double? {
        guard level > Double(limit) + tolerance else { return nil }
        return gain - (level - Double(limit) + margin)
    }

    static func zone(level: Double, limit: Int) -> DisplaySnapshot.Zone {
        if level > Double(limit) + 0.5 { return .over }
        if level > Double(limit) - 5 { return .loud }
        return .ok
    }
}

extension Comparable {
    /// This value, or the nearer end of `range` when it lies outside.
    func clamped(to range: ClosedRange<Self>) -> Self {
        min(max(self, range.lowerBound), range.upperBound)
    }
}
