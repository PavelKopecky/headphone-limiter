import Foundation

/// Published (or assumed) electro-acoustic specs of a pair of headphones and how they are driven.
/// The stored property names and raw values are persisted in `customProfiles`, so they must not change.
struct HeadphoneSpec: Codable, Equatable {
    enum Connection: String, Codable, CaseIterable, Identifiable {
        case macJack, externalAmp, wireless
        var id: String { rawValue }

        var title: String {
            switch self {
            case .macJack: "Mac Headphone Jack"
            case .externalAmp: "DAC or Amp"
            case .wireless: "Wireless"
            }
        }
    }

    enum SensitivityUnit: String, Codable, CaseIterable, Identifiable {
        case perMilliwatt, perVolt
        var id: String { rawValue }
        var title: String { self == .perMilliwatt ? "dB/mW" : "dB/V" }
    }

    /// A spec field the user enters, with the range it must fall in.
    enum Field: Equatable {
        case sensitivity, impedance, voltage

        var range: ClosedRange<Double> {
            switch self {
            case .sensitivity: 70...130
            case .impedance: 8...1000
            case .voltage: 0.1...10
            }
        }
    }

    /// Why a spec cannot give a level: a required field is empty, or a value is out of its range.
    enum Issue: Error, Equatable {
        case missing(Field)
        case outOfRange(Field)
    }

    /// No specs (wireless, or unknown wired headphones): loud program material (≈ −10 dBFS) at full volume is
    /// assumed to reach ≈ 100 dBA, the EU EN 50332 output limit, so a full-scale signal ≈ 110 dB SPL.
    static let nominalFullScaleLevel = 110.0

    var connection: Connection
    var sensitivity: Double? = nil
    var unit: SensitivityUnit = .perMilliwatt
    /// Ω. Needed for dB/mW, and on the Mac jack, whose output voltage depends on the load.
    var impedance: Double? = nil
    /// V RMS at full scale; only for an external DAC/amp.
    var outputVoltage: Double? = nil

    var needsImpedance: Bool { connection == .macJack || (connection == .externalAmp && unit == .perMilliwatt) }

    /// Estimated dB SPL for a full-scale (0 dBFS, sine-referenced) signal at maximum device volume, or the first
    /// field that is missing or out of range. `jack` is the output of this Mac's headphone jack.
    func fullScaleLevel(jack: JackVoltage) -> Result<Double, Issue> {
        Result { () throws(Issue) -> Double in
            switch try drive() {
            case .nominal:
                Self.nominalFullScaleLevel
            case .macJack(let perVolt, let impedance):
                perVolt + 20 * log10(impedance < 150 ? jack.belowHighImpedance : jack.highImpedance)
            case .amp(let perVolt, let voltage):
                perVolt + 20 * log10(voltage)
            }
        }
    }

    /// Throws the first field that is missing or out of range.
    func validate() throws(Issue) {
        _ = try drive()
    }

    /// How the headphones are driven, read from the fields that apply to the connection.
    private enum Drive {
        case nominal
        case macJack(perVolt: Double, impedance: Double)
        case amp(perVolt: Double, voltage: Double)
    }

    private func drive() throws(Issue) -> Drive {
        if connection == .wireless { return .nominal }

        let sensitivity = try checked(sensitivity, .sensitivity)
        let impedance = needsImpedance ? try checked(impedance, .impedance) : nil
        // dB SPL/mW → dB SPL/V: 1 V into Z ohms is 1000/Z mW.
        let perVolt = if unit == .perMilliwatt, let impedance { sensitivity + 10 * log10(1000 / impedance) } else { sensitivity }

        // The Mac jack always needs the impedance, so it is set here.
        if connection == .macJack, let impedance { return .macJack(perVolt: perVolt, impedance: impedance) }
        return .amp(perVolt: perVolt, voltage: try checked(outputVoltage, .voltage))
    }

    private func checked(_ value: Double?, _ field: Field) throws(Issue) -> Double {
        guard let value else { throw .missing(field) }
        guard field.range.contains(value) else { throw .outOfRange(field) }
        return value
    }
}

/// How a profile is grouped in the catalogue.
enum ProfileCategory {
    case airpods, beats, overEar, inEar, generic, custom
}

/// A headphone model the limiter knows how to estimate SPL for: catalogue presets and user-defined profiles share
/// this one representation. Estimated SPL = full-scale level + calibration offset + device gain + signal dBFS.
struct HeadphoneProfile: Identifiable, Equatable {
    /// Catalogue ids double as UserDefaults keys (`limit.<id>`, `offset.<id>`, `assignments`), so they never change.
    let id: String
    let name: String
    let brand: String?
    let category: ProfileCategory
    /// SF Symbol shown for the profile.
    let symbol: String
    let spec: HeadphoneSpec
    /// Apple Bluetooth product IDs (vendor 0x004C) that identify this model exactly.
    let productIDs: [Int]
    /// Case-insensitive substrings of a device name that suggest this model; the longest matching pattern wins.
    /// A family's generic name ("AirPods Pro", "Powerbeats Pro") belongs to its newest model; a model whose name
    /// carries its generation ("Studio3", "Studio Buds +") gets its own pattern.
    let namePatterns: [String]
    /// For AirPods and Beats, higher is newer; 0 otherwise.
    let releaseOrder: Int

    /// A catalogue entry. Presets are compile-time data, so an invalid spec is a programmer error.
    static func preset(
        id: String, name: String, brand: String?, category: ProfileCategory, symbol: String, spec: HeadphoneSpec,
        productIDs: [Int] = [], namePatterns: [String] = [], releaseOrder: Int = 0
    ) -> HeadphoneProfile {
        assert((try? spec.validate()) != nil, "Invalid preset spec: \(id)")
        return HeadphoneProfile(
            id: id, name: name, brand: brand, category: category, symbol: symbol, spec: spec,
            productIDs: productIDs, namePatterns: namePatterns, releaseOrder: releaseOrder)
    }

    /// A user-defined profile; fails when the spec cannot give a level.
    init(customID id: String, name: String, spec: HeadphoneSpec) throws(HeadphoneSpec.Issue) {
        try spec.validate()
        self.init(
            id: id, name: name, brand: nil, category: .custom,
            symbol: spec.connection == .wireless ? "earbuds" : "headphones", spec: spec,
            productIDs: [], namePatterns: [], releaseOrder: 0)
    }

    private init(
        id: String, name: String, brand: String?, category: ProfileCategory, symbol: String, spec: HeadphoneSpec,
        productIDs: [Int], namePatterns: [String], releaseOrder: Int
    ) {
        self.id = id
        self.name = name
        self.brand = brand
        self.category = category
        self.symbol = symbol
        self.spec = spec
        self.productIDs = productIDs
        self.namePatterns = namePatterns
        self.releaseOrder = releaseOrder
    }

    static func newCustomID() -> String { "custom-\(UUID().uuidString)" }

    var isCustom: Bool { category == .custom }

    /// Profiles whose level rests on an assumption rather than published specs get a calibration offset.
    var needsCalibration: Bool { spec.connection == .wireless }

    /// Estimated dB SPL for a full-scale signal at maximum volume, including the calibration offset where it applies.
    /// Every profile has a valid spec: presets are asserted, custom profiles are validated when created.
    func calibratedFullScale(offset: Int, jack: JackVoltage) -> Double {
        let level = (try? spec.fullScaleLevel(jack: jack).get()) ?? HeadphoneSpec.nominalFullScaleLevel
        return level + (needsCalibration ? Double(offset) : 0)
    }
}
