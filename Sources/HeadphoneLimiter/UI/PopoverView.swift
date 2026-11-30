import SwiftUI

/// The popover. It renders a `DisplaySnapshot` and calls back through `LimiterActions`, so it can be rendered from
/// fixtures without the audio engine.
struct PopoverView: View {
    let snapshot: DisplaySnapshot
    let actions: LimiterActions
    // An ObservableObject rather than @State: the Command Line Tools lack the SwiftUI macro plugin @State needs.
    @StateObject private var form: FormState

    /// The custom headphones form, when open; it replaces the rest of the popover.
    final class FormState: ObservableObject {
        @Published var draft: CustomProfileDraft?
        init(draft: CustomProfileDraft?) { self.draft = draft }
    }

    init(snapshot: DisplaySnapshot, actions: LimiterActions, draft: CustomProfileDraft? = nil) {
        self.snapshot = snapshot
        self.actions = actions
        _form = StateObject(wrappedValue: FormState(draft: draft))
    }

    private var profile: HeadphoneProfile? { snapshot.mode.profile }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header

            if form.draft != nil {
                CustomProfileForm(
                    draft: $form.draft, jack: snapshot.jack,
                    save: actions.saveCustomProfile, delete: actions.deleteCustomProfile)
            } else {
                content
            }

            footer
        }
        .padding(14)
        .frame(width: 320)
    }

    @ViewBuilder private var content: some View {
        switch snapshot.mode {
        case .limiting(let profile):
            LevelCard(reading: snapshot.reading, limit: snapshot.limit)
            if !snapshot.noVolumeControl {
                VolumeCard(volume: snapshot.volume, ceiling: snapshot.ceiling)
            }
            if case .bound(_, cause: let cause) = snapshot.reading, cause != .waiting {
                PermissionNotice(cause: cause)
            }
            LimitCard(profile: profile, limit: snapshot.limit, offset: snapshot.offset, actions: actions)
        case .unknown(let suggestion):
            Card {
                HStack {
                    if let suggestion {
                        Button(suggestion.name) { actions.assign(suggestion) }
                    }
                    Spacer()
                    Button("Not Headphones") { actions.assign(nil) }
                }
            }
        case .notLimited, .noDevice:
            EmptyView()
        }
    }

    private var header: some View {
        HStack(spacing: 10) {
            Image(systemName: profile?.symbol ?? "speaker.wave.2.fill")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 32, height: 32)
                .background(Circle().fill(snapshot.enabled && profile != nil ? Color.accentColor.gradient : Color.gray.gradient))

            VStack(alignment: .leading, spacing: 1) {
                Text(snapshot.deviceName ?? "No Output").font(.headline).lineLimit(1)
                if snapshot.deviceName != nil {
                    ProfileMenu(snapshot: snapshot, actions: actions) { form.draft = $0 }
                        .disabled(form.draft != nil)
                }
            }

            Spacer()

            Toggle("Limit Loudness", isOn: Binding(get: { snapshot.enabled }, set: actions.setEnabled))
                .toggleStyle(.switch)
                .labelsHidden()
                .controlSize(.small)
                .disabled(profile == nil)
                .help("Limit Loudness")
        }
    }

    private var footer: some View {
        HStack {
            Spacer()
            Button("Quit Headphone Limiter") { NSApp.terminate(nil) }
                .buttonStyle(.borderless)
                .font(.caption)
                .keyboardShortcut("q")
        }
    }
}

/// Chooses what the current output is.
private struct ProfileMenu: View {
    let snapshot: DisplaySnapshot
    let actions: LimiterActions
    let openForm: (CustomProfileDraft) -> Void

    private var current: HeadphoneProfile? { snapshot.mode.profile }

    private var title: String {
        switch snapshot.mode {
        case .limiting(let profile): profile.name
        case .notLimited: "Not Headphones"
        case .unknown, .noDevice: "Headphones"
        }
    }

    var body: some View {
        Menu {
            if let current { item(current) }
            ForEach(snapshot.recentProfiles) { item($0) }
            Divider()
            group("AirPods", category: .airpods)
            group("Beats", category: .beats)
            group("Over-Ear & On-Ear", category: .overEar)
            group("In-Ear", category: .inEar)
            ForEach(HeadphoneProfile.catalog.filter { $0.category == .generic }) { item($0) }

            if !snapshot.customProfiles.isEmpty {
                Divider()
                Section("My Headphones") {
                    ForEach(snapshot.customProfiles) { item($0) }
                }
            }

            Divider()
            Button("New Headphones…") { openForm(CustomProfileDraft()) }
            if let current, current.isCustom {
                Button("Edit \"\(current.name)\"…") { openForm(CustomProfileDraft(editing: current)) }
            }
            Divider()
            Toggle(isOn: Binding(get: { snapshot.mode == .notLimited }, set: { _ in actions.assign(nil) })) {
                Label("Not Headphones", systemImage: "speaker.wave.2")
            }
        } label: {
            Text(title).font(.caption)
        }
        .menuStyle(.borderlessButton)
        .fixedSize()
    }

    /// AirPods and Beats newest first; other categories in brand submenus.
    @ViewBuilder
    private func group(_ title: String, category: ProfileCategory) -> some View {
        let profiles = HeadphoneProfile.catalog.filter { $0.category == category }
        Menu(title) {
            if category == .airpods || category == .beats {
                ForEach(profiles.sorted { $0.releaseOrder > $1.releaseOrder }) { item($0) }
            } else {
                let brands = Set(profiles.compactMap(\.brand)).sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
                ForEach(brands, id: \.self) { brand in
                    Menu(brand) {
                        // Standard comparison orders the numbers in names: "DT 770 PRO 32 Ω" before "250 Ω".
                        let models = profiles.filter { $0.brand == brand }
                            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
                        ForEach(models) { item($0) }
                    }
                }
            }
        }
    }

    private func item(_ profile: HeadphoneProfile) -> some View {
        Toggle(isOn: Binding(get: { current?.id == profile.id }, set: { _ in actions.assign(profile) })) {
            Label(profile.name, systemImage: profile.symbol)
        }
    }
}

// MARK: - Cards

struct Card<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(12)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.primary.opacity(0.06)))
    }
}

/// The listening level, shown like the iPhone's headphone level meter.
private struct LevelCard: View {
    let reading: DisplaySnapshot.Reading
    let limit: Int

    private var level: Int? {
        switch reading {
        case .level(let level, _), .bound(let level, _): level
        case .silent, .muted: nil
        }
    }

    private var isBound: Bool {
        if case .bound = reading { true } else { false }
    }

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    if isBound {
                        Text("≤").font(.system(size: 22, weight: .medium, design: .rounded)).foregroundStyle(.secondary)
                    }
                    if let level {
                        Text("\(level)")
                            .font(.system(size: 40, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                            .contentTransition(.numericText())
                    } else if reading == .muted {
                        Image(systemName: "speaker.slash.fill").font(.system(size: 28)).foregroundStyle(.tertiary)
                    } else {
                        Capsule().fill(.tertiary).frame(width: 24, height: 4)
                    }
                    Text("dB")
                        .font(.system(size: 17, weight: .medium, design: .rounded))
                        .foregroundStyle(level == nil ? .tertiary : .secondary)
                    Spacer()
                }
                .frame(height: 52)
                .animation(.smooth(duration: 0.25), value: level)

                LevelMeter(level: isBound ? nil : level, limit: limit)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Headphone Level")
        .accessibilityValue(accessibilityValue)
    }

    private var accessibilityValue: String {
        switch reading {
        case .level(let level, _): "\(level) decibels, limit \(limit)"
        case .bound(let level, _): "At most \(level) decibels"
        case .silent: "Silent"
        case .muted: "Muted"
        }
    }
}

/// Segmented bar from 40 to 110 dB; each segment has the colour of the zone its own level falls in.
private struct LevelMeter: View {
    let level: Int?
    let limit: Int

    private static let range = 40.0...110.0
    private static let segments = 35

    private func fraction(_ value: Double) -> Double {
        (min(max(value, Self.range.lowerBound), Self.range.upperBound) - Self.range.lowerBound)
            / (Self.range.upperBound - Self.range.lowerBound)
    }

    private func color(forSegmentAt db: Double) -> Color {
        switch LimitPolicy.zone(level: db, limit: limit) {
        case .ok: .green
        case .loud: .yellow
        case .over: .red
        }
    }

    var body: some View {
        GeometryReader { geometry in
            let spacing = 2.0
            let width = (geometry.size.width - spacing * Double(Self.segments - 1)) / Double(Self.segments)
            let lit = level.map { Int(fraction(Double($0)) * Double(Self.segments)) } ?? 0

            ZStack(alignment: .leading) {
                HStack(spacing: spacing) {
                    ForEach(0..<Self.segments, id: \.self) { index in
                        let db = Self.range.lowerBound
                            + (Double(index) + 0.5) / Double(Self.segments) * (Self.range.upperBound - Self.range.lowerBound)
                        RoundedRectangle(cornerRadius: 2, style: .continuous)
                            .fill(index < lit ? color(forSegmentAt: db) : Color.primary.opacity(0.1))
                            .frame(width: width)
                    }
                }

                Capsule()
                    .fill(Color.primary)
                    .frame(width: 2, height: geometry.size.height + 6)
                    .offset(x: fraction(Double(limit)) * geometry.size.width - 1)
            }
            .animation(.smooth(duration: 0.2), value: lit)
        }
        .frame(height: 14)
    }
}

/// Read-only volume gauge; the range above the ceiling is off limits, like the iPhone's reduced maximum.
private struct VolumeCard: View {
    let volume: Double?
    let ceiling: Double?

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "speaker.fill").font(.caption).foregroundStyle(.secondary)
            GeometryReader { geometry in
                let width = geometry.size.width
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.primary.opacity(0.1))

                    if let ceiling, ceiling < 1 {
                        UnevenRoundedRectangle(bottomTrailingRadius: 3, topTrailingRadius: 3)
                            .fill(Color.orange.opacity(0.35))
                            .frame(width: width * (1 - ceiling))
                            .offset(x: width * ceiling)
                    }

                    Capsule()
                        .fill(Color.primary.opacity(0.75))
                        .frame(width: max(4, width * (volume ?? 0)))
                }
                .animation(.smooth(duration: 0.2), value: volume)
                .animation(.smooth(duration: 0.2), value: ceiling)
            }
            .frame(height: 6)
            Image(systemName: "speaker.wave.3.fill").font(.caption).foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Volume")
        .accessibilityValue(accessibilityValue)
    }

    private var accessibilityValue: String {
        let percent = { (fraction: Double) in Int((fraction * 100).rounded()) }
        guard let volume else { return "" }
        guard let ceiling else { return "\(percent(volume)) percent" }
        return "\(percent(volume)) percent, maximum \(percent(ceiling)) percent"
    }
}

private struct PermissionNotice: View {
    let cause: DisplaySnapshot.BoundCause

    var body: some View {
        switch cause {
        case .probablyDenied:
            Button {
                if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AudioCapture") {
                    NSWorkspace.shared.open(url)
                }
            } label: {
                Label("Allow Audio Recording…", systemImage: "waveform.badge.mic").frame(maxWidth: .infinity)
            }
        case .tapError(let error):
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
                .help(error)
                .accessibilityLabel(error)
        case .waiting:
            EmptyView()
        }
    }
}

/// Maximum level for the active headphones, plus calibration for those without published specs.
private struct LimitCard: View {
    let profile: HeadphoneProfile
    let limit: Int
    let offset: Int
    let actions: LimiterActions

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                Text("Limit")
                Slider(
                    value: Binding(get: { Double(limit) }, set: { actions.setLimit(Int($0.rounded())) }),
                    in: Double(LimitPolicy.limitRange.lowerBound)...Double(LimitPolicy.limitRange.upperBound))
                Text("\(limit) dB").monospacedDigit().frame(width: 52, alignment: .trailing)
            }

            if profile.needsCalibration {
                HStack(spacing: 10) {
                    Image(systemName: "tuningfork").foregroundStyle(.secondary).help("Calibration")
                    Spacer()
                    Text(offset == 0 ? "0 dB" : offset > 0 ? "+\(offset) dB" : "−\(-offset) dB")
                        .monospacedDigit()
                        .frame(width: 52, alignment: .trailing)
                    Stepper(
                        "Calibration",
                        value: Binding(get: { offset }, set: actions.setOffset),
                        in: LimitPolicy.offsetRange)
                        .labelsHidden()
                }
            }
        }
    }
}
