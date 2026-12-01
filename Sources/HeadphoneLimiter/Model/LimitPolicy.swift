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
    /// Mean power below −90 dBFS counts as silence.
    static let silencePower = 1e-9

    /// Volume ceiling, like the iPhone: the highest device gain (dB) at which a full-scale signal reaches the limit.
    static func maxGain(limit: Int, calibratedFullScale: Double) -> Double {
        Double(limit) - calibratedFullScale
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
