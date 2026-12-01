import SwiftUI

/// Form input for a custom headphone profile, kept as text until it validates.
@MainActor
final class ProfileDraft: ObservableObject {
    /// The custom profile being edited; nil for a new or duplicated one.
    let editingID: String?
    @Published var name: String
    @Published var connection: HeadphoneSpec.Connection
    @Published var unit: HeadphoneSpec.SensitivityUnit
    @Published var sensitivity: String
    @Published var impedance: String
    @Published var voltage: String
    /// The first click on Delete arms it for 3 s; a second click deletes.
    @Published private(set) var isDeleteArmed = false
    /// The last level the specs gave. It holds the result row while a spec field passes through values that give
    /// none, such as "9" on the way to "96", so the buttons below it stay put.
    var heldLevel: Double?
    private var disarm: Task<Void, Never>?

    private static let deleteArmedDuration = Duration.seconds(3)

    init() {
        editingID = nil
        name = ""
        connection = .macJack
        unit = .perMilliwatt
        sensitivity = ""
        impedance = ""
        voltage = ""
    }

    private init(editingID: String?, name: String, spec: HeadphoneSpec) {
        self.editingID = editingID
        self.name = name
        connection = spec.connection
        unit = spec.unit
        sensitivity = Self.format(spec.sensitivity)
        impedance = Self.format(spec.impedance)
        voltage = Self.format(spec.outputVoltage)
    }

    convenience init(editing profile: HeadphoneProfile) {
        self.init(editingID: profile.id, name: profile.name, spec: profile.spec)
    }

    /// A new profile prefilled with a preset's specs.
    convenience init(duplicating preset: HeadphoneProfile) {
        self.init(editingID: nil, name: "\(preset.name) Custom", spec: preset.spec)
    }

    var showsSensitivity: Bool { connection != .wireless }
    var showsImpedance: Bool { showsSensitivity && HeadphoneSpec(connection: connection, unit: unit).needsImpedance }
    var showsVoltage: Bool { connection == .externalAmp }

    /// Only the fields that apply to the chosen connection.
    var spec: HeadphoneSpec {
        guard showsSensitivity else { return HeadphoneSpec(connection: .wireless) }
        return HeadphoneSpec(
            connection: connection,
            sensitivity: Self.parse(sensitivity),
            unit: unit,
            impedance: showsImpedance ? Self.parse(impedance) : nil,
            outputVoltage: showsVoltage ? Self.parse(voltage) : nil)
    }

    /// The first shown field, other than the one being edited, that holds something other than a number in its range.
    /// Empty fields are only missing, and the field being edited may hold the start of a valid number.
    func invalidField(editing: HeadphoneSpec.Field?) -> HeadphoneSpec.Field? {
        let fields: [(field: HeadphoneSpec.Field, text: String, shown: Bool)] = [
            (.sensitivity, sensitivity, showsSensitivity),
            (.impedance, impedance, showsImpedance),
            (.voltage, voltage, showsVoltage),
        ]
        return fields.first { field, text, shown in
            guard shown, field != editing, !text.trimmingCharacters(in: .whitespaces).isEmpty else { return false }
            return Self.parse(text).map { !field.range.contains($0) } ?? true
        }?.field
    }

    /// The profile to save, or nil while the name or specs are invalid.
    var profile: HeadphoneProfile? {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return nil }
        return try? HeadphoneProfile(customID: editingID ?? HeadphoneProfile.newCustomID(), name: name, spec: spec)
    }

    func armDelete() {
        isDeleteArmed = true
        disarm?.cancel()
        disarm = Task { [weak self] in
            try? await Task.sleep(for: Self.deleteArmedDuration)
            guard !Task.isCancelled else { return }
            self?.isDeleteArmed = false
        }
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

/// Creates, edits or duplicates a custom profile (docs/DESIGN.md §7). It replaces everything below the header; the
/// Delete button's presence marks edit mode.
struct ProfileForm: View {
    @ObservedObject var draft: ProfileDraft
    /// Output of this Mac's headphone jack, for the level of Mac Headphone Jack profiles.
    let jack: JackVoltage
    let actions: LimiterActions
    let ui: PopoverUIState
    @FocusState private var focus: FormField?

    var body: some View {
        let editing: HeadphoneSpec.Field? = if case .spec(let field) = focus { field } else { nil }
        let invalidField = draft.invalidField(editing: editing)
        let level = try? draft.spec.fullScaleLevel(jack: jack).get()
        let shownLevel = level ?? (editing != nil ? draft.heldLevel : nil)
        let showsResult = invalidField != nil || shownLevel != nil

        VStack(alignment: .leading, spacing: Design.sectionSpacing) {
            VStack(spacing: 0) {
                row("Name", isFirst: true) {
                    TextField("", text: $draft.name)
                        .textFieldStyle(.plain)
                        .multilineTextAlignment(.trailing)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .focused($focus, equals: .name)
                        .fieldWell(focused: focus == .name)
                        .accessibilityLabel("Name")
                }

                row("Connection") {
                    Picker("Connection", selection: $draft.connection) {
                        ForEach(HeadphoneSpec.Connection.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.menu)
                    .buttonStyle(.borderless)
                    .labelsHidden()
                    .fixedSize()
                    // The chevron ends at the content edge, like the unit pop-up's below it.
                    .padding(.trailing, -Design.popUpTrailingInset)
                }

                if draft.showsSensitivity {
                    row("Sensitivity", invalid: invalidField == .sensitivity) {
                        NumberField(label: "Sensitivity", text: $draft.sensitivity, field: .sensitivity, focus: $focus)
                        Picker("Sensitivity", selection: $draft.unit) {
                            ForEach(HeadphoneSpec.SensitivityUnit.allCases) { Text($0.title).tag($0) }
                        }
                        .pickerStyle(.menu)
                        .buttonStyle(.borderless)
                        .labelsHidden()
                        .fixedSize()
                        .frame(width: Design.formUnitWidth, alignment: .leading)
                    }
                }

                if draft.showsImpedance {
                    row("Impedance", invalid: invalidField == .impedance) {
                        NumberField(label: "Impedance", text: $draft.impedance, field: .impedance, focus: $focus)
                        UnitLabel(unit: "Ω")
                    }
                }

                if draft.showsVoltage {
                    row("Voltage", invalid: invalidField == .voltage) {
                        NumberField(label: "Voltage", text: $draft.voltage, field: .voltage, focus: $focus)
                        UnitLabel(unit: "V")
                    }
                }
            }
            .background(Design.platter, in: Design.platterShape)

            if showsResult {
                ResultRow(invalidField: invalidField, level: shownLevel)
                    .padding(.horizontal, Design.formInset)
                    .motionTransition(.row)
            }

            buttons
        }
        // Rows coming and going move the result and the buttons too.
        .motion(.row, value: draft.connection)
        .motion(.row, value: draft.unit)
        .motion(.row, value: showsResult)
        .onAppear { focus = .name }
        .onChange(of: level, initial: true) { _, level in
            if let level { draft.heldLevel = level }
        }
        .onChange(of: focus) {
            // Editing ended or moved on with specs that give no level: the row shows what they give now.
            if level == nil { draft.heldLevel = nil }
        }
        // Return ends editing, so an out-of-range value shows even though Save stays disabled.
        .onSubmit { focus = nil }
        .onChange(of: invalidField) { _, field in
            // The red label is not spoken, so VoiceOver hears the valid range instead.
            if let field { AccessibilityNotification.Announcement(field.rangeText).post() }
        }
    }

    private var buttons: some View {
        GlassEffectContainer(spacing: Design.glassSpacing) {
            HStack(spacing: Design.formControlSpacing) {
                if let id = draft.editingID {
                    Button(draft.isDeleteArmed ? "Delete?" : "Delete", role: .destructive) {
                        if draft.isDeleteArmed {
                            actions.deleteCustomProfile(id: id)
                            ui.page = .main
                        } else {
                            draft.armDelete()
                            // A changed title is not spoken.
                            AccessibilityNotification.Announcement("Delete?").post()
                        }
                    }
                    .buttonStyle(.glass)
                    .foregroundStyle(.red)
                }

                Spacer()

                Button("Cancel") { ui.page = .main }
                    .buttonStyle(.glass)
                    .keyboardShortcut(.cancelAction)

                Button("Save") {
                    guard let profile = draft.profile else { return }
                    actions.saveCustomProfile(profile)
                    ui.page = .main
                }
                .buttonStyle(.glassProminent)
                .keyboardShortcut(.defaultAction)
                .disabled(draft.profile == nil)
            }
        }
    }

    /// A row of the group, with the divider above it unless it is the first. Rows that come and go bring their
    /// divider with them.
    private func row(
        _ label: String, invalid: Bool = false, isFirst: Bool = false, @ViewBuilder field: () -> some View
    ) -> some View {
        VStack(spacing: 0) {
            if !isFirst {
                Divider().padding(.horizontal, Design.formInset)
            }

            HStack(spacing: Design.formControlSpacing) {
                Text(label)
                    .foregroundStyle(invalid ? AnyShapeStyle(.red) : AnyShapeStyle(.primary))
                    .accessibilityHidden(true)
                Spacer(minLength: Design.formControlSpacing)
                field()
            }
            .frame(height: Design.formRowHeight)
            .padding(.horizontal, Design.formInset)
        }
        .motionTransition(.row)
    }
}

/// The form's text fields, for keyboard focus.
private enum FormField: Hashable {
    case name
    case spec(HeadphoneSpec.Field)
}

private struct NumberField: View {
    let label: String
    @Binding var text: String
    let field: HeadphoneSpec.Field
    var focus: FocusState<FormField?>.Binding

    var body: some View {
        TextField("", text: $text)
            .textFieldStyle(.plain)
            .multilineTextAlignment(.trailing)
            .monospacedDigit()
            .focused(focus, equals: .spec(field))
            .fieldWell(focused: focus.wrappedValue == .spec(field))
            .frame(width: Design.numericFieldWidth)
            .accessibilityLabel(label)
    }
}

private extension View {
    /// A faint well behind a plain text field, so an empty field still shows where to type, with the system focus
    /// ring around it while the field has keyboard focus.
    func fieldWell(focused: Bool) -> some View {
        let ring = Design.focusRingWidth

        return padding(.horizontal, Design.fieldWellPadding.width)
            .padding(.vertical, Design.fieldWellPadding.height)
            .background(Design.faintFill, in: RoundedRectangle(cornerRadius: Design.fieldWellRadius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: Design.fieldWellRadius + ring, style: .continuous)
                    .strokeBorder(Color(nsColor: .keyboardFocusIndicatorColor), lineWidth: ring)
                    .padding(-ring)
                    .opacity(focused ? 1 : 0)
            }
    }
}

private struct UnitLabel: View {
    let unit: String

    var body: some View {
        Text(unit)
            .foregroundStyle(.secondary)
            // Starts where the text of the unit pop-up above it starts.
            .padding(.leading, Design.popUpTextInset)
            .frame(width: Design.formUnitWidth, alignment: .leading)
    }
}

/// The level the specs give at full volume, or the valid range of an invalid field.
private struct ResultRow: View {
    let invalidField: HeadphoneSpec.Field?
    let level: Double?

    var body: some View {
        HStack {
            if let invalidField {
                Label {
                    Text(invalidField.rangeText)
                        .foregroundStyle(.secondary)
                } icon: {
                    Image(systemName: "exclamationmark.circle.fill")
                        .foregroundStyle(Design.attention)
                }
                .font(.subheadline)
            } else if let level {
                let rounded = Int(level.rounded())
                Image(systemName: "speaker.wave.3.fill")
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
                Spacer()
                Text("≈ \(rounded) dB")
                    .font(Design.formResult)
                    .monospacedDigit()
                    .numericTransition(rounded)
            }
        }
        .frame(maxWidth: .infinity, minHeight: Design.resultRowHeight, maxHeight: Design.resultRowHeight, alignment: .leading)
    }
}

private extension HeadphoneSpec.Field {
    /// The valid range, e.g. "8–1000 Ω".
    var rangeText: String {
        let unit = switch self {
        case .sensitivity: "dB"
        case .impedance: "Ω"
        case .voltage: "V"
        }
        let number = FloatingPointFormatStyle<Double>.number.grouping(.never)
        return "\(range.lowerBound.formatted(number))–\(range.upperBound.formatted(number)) \(unit)"
    }
}
