/// Maximum RMS output voltage of the Mac's built-in headphone jack at full volume, by load impedance.
struct JackVoltage: Equatable {
    /// V RMS into loads below 150 Ω.
    let belowHighImpedance: Double
    /// V RMS into loads from 150 Ω up (Apple specifies 150 Ω–1 kΩ).
    let highImpedance: Double
}

/// Headphone jack output of Apple silicon Macs, per Apple's "Use high-impedance headphones with your Mac"
/// (https://support.apple.com/en-us/108351).
enum MacJack {
    /// Every other Apple silicon Mac has the adaptive high-impedance jack. This is also the fallback for unknown
    /// and future models: it is the loudest documented output, so it never underestimates the level.
    private static let adaptive = JackVoltage(belowHighImpedance: 1.25, highImpedance: 3)

    /// The first M1 Macs have no high-impedance mode, and Apple publishes no figure for them. Their Cirrus CS42L83
    /// codec tops out near 1.0–1.14 V RMS, so 1.25 V at any load errs loud.
    private static let fixed = JackVoltage(belowHighImpedance: 1.25, highImpedance: 1.25)
    private static let fixedModels: Set<String> = ["MacBookAir10,1", "MacBookPro17,1", "Macmini9,1", "iMac21,1", "iMac21,2"]

    /// - Parameter hwModel: the `hw.model` sysctl value, e.g. "Mac14,2".
    static func voltage(forModel hwModel: String) -> JackVoltage {
        fixedModels.contains(hwModel) ? fixed : adaptive
    }
}
