import SwiftUI

/// Form input for a custom headphone profile, kept as text until it validates.
struct CustomProfileDraft {
    var id: String?
    var name = ""
    var connection = HeadphoneSpec.Connection.macJack
    var unit = HeadphoneSpec.SensitivityUnit.perMilliwatt
    var sensitivity = ""
    var impedance = ""
    var voltage = ""

    init() {}

    init(editing profile: HeadphoneProfile) {
        id = profile.id
        name = profile.name
        connection = profile.spec.connection
        unit = profile.spec.unit
        sensitivity = Self.format(profile.spec.sensitivity)
        impedance = Self.format(profile.spec.impedance)
        voltage = Self.format(profile.spec.outputVoltage)
    }

    var needsImpedance: Bool { HeadphoneSpec(connection: connection, unit: unit).needsImpedance }

    /// Only the fields that apply to the chosen connection.
    var spec: HeadphoneSpec {
        guard connection != .wireless else { return HeadphoneSpec(connection: .wireless) }
        return HeadphoneSpec(
            connection: connection,
            sensitivity: Self.parse(sensitivity),
            unit: unit,
            impedance: needsImpedance ? Self.parse(impedance) : nil,
            outputVoltage: connection == .externalAmp ? Self.parse(voltage) : nil)
    }

    var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    /// The profile to save, or nil while the name or specs are invalid.
    var profile: HeadphoneProfile? {
        guard !trimmedName.isEmpty else { return nil }
        return try? HeadphoneProfile(customID: id ?? HeadphoneProfile.newCustomID(), name: trimmedName, spec: spec)
    }

    /// Reads a plain number in the user's locale (e.g. "96,5" in Czech).
    private static let parser: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.isLenient = false
        return formatter
    }()

    private static let formatter: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.usesGroupingSeparator = false
        formatter.maximumFractionDigits = 2
        return formatter
    }()

    /// Accepts a number in the user's locale or with a dot; anything else is rejected.
    private static func parse(_ text: String) -> Double? {
        let text = text.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return nil }
        return parser.number(from: text)?.doubleValue ?? Double(text)
    }

    private static func format(_ value: Double?) -> String {
        value.flatMap { formatter.string(from: $0 as NSNumber) } ?? ""
    }
}

/// Enter or edit a custom headphone profile; shows the resulting full-volume level live.
struct CustomProfileForm: View {
    @Binding var draft: CustomProfileDraft?
    /// Output of this Mac's headphone jack, for the level of Mac Headphone Jack profiles.
    let jack: JackVoltage
    let save: (HeadphoneProfile) -> Void
    let delete: (_ id: String) -> Void

    var body: some View {
        if let current = draft {
            Card {
                VStack(alignment: .leading, spacing: 10) {
                    TextField("Name", text: field(\.name))
                        .textFieldStyle(.roundedBorder)

                    Picker("Connection", selection: field(\.connection)) {
                        ForEach(HeadphoneSpec.Connection.allCases) { Text($0.title).tag($0) }
                    }
                    .labelsHidden()

                    if current.connection != .wireless {
                        numberRow("Sensitivity", text: field(\.sensitivity)) {
                            Picker("Unit", selection: field(\.unit)) {
                                ForEach(HeadphoneSpec.SensitivityUnit.allCases) { Text($0.title).tag($0) }
                            }
                            .pickerStyle(.segmented)
                            .labelsHidden()
                            .fixedSize()
                        }
                        if current.needsImpedance {
                            numberRow("Impedance", text: field(\.impedance)) { unitLabel("Ω") }
                        }
                        if current.connection == .externalAmp {
                            numberRow("Voltage", text: field(\.voltage)) { unitLabel("V") }
                        }
                    }

                    Divider()
                    result(current.spec.fullScaleLevel(jack: jack))
                    buttons(current)
                }
            }
        }
    }

    private func result(_ level: Result<Double, HeadphoneSpec.Issue>) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            switch level {
            case .success(let level):
                Text("≈ \(Int(level.rounded())) dB")
                    .font(.system(size: 22, weight: .semibold, design: .rounded))
                    .monospacedDigit()
            case .failure(.outOfRange(let field)):
                Label(Self.rangeText(field), systemImage: "exclamationmark.circle.fill")
                    .font(.caption)
                    .foregroundStyle(.orange)
            case .failure(.missing):
                EmptyView()
            }
        }
        .frame(minHeight: 28)
    }

    private func buttons(_ current: CustomProfileDraft) -> some View {
        HStack {
            if let id = current.id {
                Button("Delete", role: .destructive) {
                    delete(id)
                    draft = nil
                }
                .buttonStyle(.borderless)
                .foregroundStyle(.red)
            }
            Spacer()
            Button("Cancel") { draft = nil }
                .keyboardShortcut(.cancelAction)
            Button("Save") {
                guard let profile = current.profile else { return }
                save(profile)
                draft = nil
            }
            .keyboardShortcut(.defaultAction)
            .buttonStyle(.borderedProminent)
            .disabled(current.profile == nil)
        }
        .controlSize(.small)
    }

    /// The valid range of a field, e.g. "8–1000 Ω".
    private static func rangeText(_ field: HeadphoneSpec.Field) -> String {
        let unit = switch field {
        case .sensitivity: "dB"
        case .impedance: "Ω"
        case .voltage: "V"
        }
        let number = FloatingPointFormatStyle<Double>.number.grouping(.never)
        return "\(field.range.lowerBound.formatted(number))–\(field.range.upperBound.formatted(number)) \(unit)"
    }

    private func numberRow(
        _ title: String, text: Binding<String>, @ViewBuilder trailing: () -> some View
    ) -> some View {
        HStack(spacing: 8) {
            Text(title).font(.callout).frame(width: 78, alignment: .leading)
            TextField("", text: text)
                .textFieldStyle(.roundedBorder)
                .multilineTextAlignment(.trailing)
                .monospacedDigit()
            trailing()
        }
    }

    private func unitLabel(_ unit: String) -> some View {
        Text(unit).font(.callout).foregroundStyle(.secondary).frame(minWidth: 40, alignment: .leading)
    }

    /// Binds one field of the open draft.
    private func field<Value>(_ keyPath: WritableKeyPath<CustomProfileDraft, Value>) -> Binding<Value> {
        Binding(
            get: { (draft ?? CustomProfileDraft())[keyPath: keyPath] },
            set: { draft?[keyPath: keyPath] = $0 })
    }
}
