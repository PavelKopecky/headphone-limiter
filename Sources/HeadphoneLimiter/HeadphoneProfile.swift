import CoreAudio
import Foundation

/// Published (or assumed) electro-acoustic specs of a pair of headphones and how they are driven.
struct HeadphoneSpec: Codable, Equatable {
    enum Connection: String, Codable, CaseIterable, Identifiable {
        case macJack, externalAmp, wireless
        var id: String { rawValue }

        var title: String {
            switch self {
            case .macJack: "Wired (Mac headphone jack)"
            case .externalAmp: "Wired (other DAC/amp)"
            case .wireless: "Bluetooth / wireless"
            }
        }
    }

    enum SensitivityUnit: String, Codable, CaseIterable, Identifiable {
        case perMilliwatt, perVolt
        var id: String { rawValue }
        var title: String { self == .perMilliwatt ? "dB/mW" : "dB/V" }
    }

    struct Issue: Error, Equatable {
        let message: String
    }

    static let sensitivityRange = 70.0...130.0
    static let impedanceRange = 8.0...1000.0
    static let voltageRange = 0.1...10.0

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

    /// Estimated dB SPL for a full-scale (0 dBFS, sine-referenced) signal at maximum device volume,
    /// or the first reason the specs are incomplete or out of range.
    func fullScaleLevel() -> Result<Double, Issue> {
        if connection == .wireless { return .success(Self.nominalFullScaleLevel) }

        guard let sensitivity else { return .failure(Issue(message: "Enter the sensitivity")) }
        guard Self.sensitivityRange.contains(sensitivity) else {
            return .failure(Issue(message: "Sensitivity must be 70–130 dB"))
        }

        let needsImpedance = unit == .perMilliwatt || connection == .macJack
        if needsImpedance {
            guard let impedance else { return .failure(Issue(message: "Enter the impedance")) }
            if connection == .macJack, impedance > Self.impedanceRange.upperBound {
                return .failure(Issue(message: "The Mac jack does not support loads above 1 kΩ"))
            }
            guard Self.impedanceRange.contains(impedance) else {
                return .failure(Issue(message: "Impedance must be 8–1000 Ω"))
            }
        }

        // dB SPL/mW → dB SPL/V: 1 V into Z ohms is 1000/Z mW.
        let perVolt = unit == .perVolt ? sensitivity : sensitivity + 10 * log10(1000 / impedance!)

        let voltage: Double
        switch connection {
        case .macJack:
            // Apple HT212856 (MacBook Pro 2021 and later): 1.25 V RMS below 150 Ω, 3 V RMS for 150 Ω–1 kΩ.
            voltage = impedance! < 150 ? 1.25 : 3
        case .externalAmp:
            guard let outputVoltage else { return .failure(Issue(message: "Enter the output voltage")) }
            guard Self.voltageRange.contains(outputVoltage) else {
                return .failure(Issue(message: "Output voltage must be 0.1–10 V"))
            }
            voltage = outputVoltage
        case .wireless:
            preconditionFailure("handled above")
        }

        return .success(perVolt + 20 * log10(voltage))
    }
}

/// A headphone model the limiter knows how to estimate SPL for: built-in presets and user-defined profiles
/// share this one representation. Estimated SPL = `fullScaleLevel` + calibration offset + device gain + signal dBFS.
struct HeadphoneProfile: Identifiable, Equatable, Codable {
    let id: String
    let name: String
    let spec: HeadphoneSpec
    let fullScaleLevel: Double

    init(id: String, name: String, spec: HeadphoneSpec) throws {
        self.id = id
        self.name = name
        self.spec = spec
        fullScaleLevel = try spec.fullScaleLevel().get()
    }

    private enum CodingKeys: String, CodingKey { case id, name, spec }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(
            id: container.decode(String.self, forKey: .id),
            name: container.decode(String.self, forKey: .name),
            spec: container.decode(HeadphoneSpec.self, forKey: .spec))
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(name, forKey: .name)
        try container.encode(spec, forKey: .spec)
    }

    // Built-in ids double as UserDefaults keys (limit.<id>, offset.<id>, assignments), so they must not change.
    static let dt770 = try! HeadphoneProfile(
        id: "dt770", name: "beyerdynamic DT 770 Pro 80 Ω",
        spec: HeadphoneSpec(connection: .macJack, sensitivity: 96, unit: .perMilliwatt, impedance: 80))
    static let airPodsPro2 = try! HeadphoneProfile(
        id: "airPodsPro2", name: "AirPods Pro 2", spec: HeadphoneSpec(connection: .wireless))
    static let generic = try! HeadphoneProfile(
        id: "generic", name: "Generic headphones", spec: HeadphoneSpec(connection: .wireless))

    static let builtIns = [dt770, airPodsPro2, generic]

    static func newCustomID() -> String { "custom-\(UUID().uuidString)" }

    var isBuiltIn: Bool { Self.builtIns.contains { $0.id == id } }

    /// Profiles whose level rests on an assumption rather than published specs get a calibration offset.
    var needsCalibration: Bool { spec.connection == .wireless }

    var symbol: String {
        switch id {
        case Self.airPodsPro2.id: "airpodspro"
        case Self.generic.id: "headphones.circle"
        default: spec.connection == .wireless ? "earbuds" : "headphones"
        }
    }

    /// Recognises the known headphones. The DT 770 preset applies to the Mac's analog headphone output (macOS
    /// cannot identify what is plugged into the jack); AirPods Pro are recognised by their Bluetooth device name.
    static func matching(_ device: OutputDevice) -> HeadphoneProfile? {
        if device.transport == kAudioDeviceTransportTypeBuiltIn {
            let headphoneSource = UInt32(0x6864_706E) // 'hdpn'
            if device.dataSource == headphoneSource || device.uid.localizedCaseInsensitiveContains("headphone") {
                return dt770
            }
        }
        if device.isBluetooth && device.name.localizedCaseInsensitiveContains("AirPods Pro") {
            return airPodsPro2
        }
        return nil
    }
}
