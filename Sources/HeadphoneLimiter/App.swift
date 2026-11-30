import SwiftUI

@main
struct HeadphoneLimiterApp: App {
    @StateObject private var limiter = Limiter()

    var body: some Scene {
        MenuBarExtra {
            LimiterView(limiter: limiter)
        } label: {
            if !limiter.isEnabled {
                Image(systemName: "headphones.slash")
            } else if limiter.profile != nil, limiter.mode == .measuring, let level = limiter.estimatedLevel {
                Label("\(Int(level.rounded())) dB", systemImage: "headphones").labelStyle(.titleAndIcon)
            } else {
                Image(systemName: "headphones")
            }
        }
        .menuBarExtraStyle(.window)
    }
}

// MARK: - Popover

struct LimiterView: View {
    @ObservedObject var limiter: Limiter
    // An ObservableObject rather than @State: the Command Line Tools lack the SwiftUI macro plugin @State needs.
    @StateObject private var form: FormState

    /// The custom headphones form, when open; it replaces the rest of the popover.
    final class FormState: ObservableObject {
        @Published var draft: CustomProfileDraft?
        /// The picker, opened to change what the current output is.
        @Published var isChoosingProfile = false
        init(draft: CustomProfileDraft?) { self.draft = draft }
    }

    init(limiter: Limiter, draft: CustomProfileDraft? = nil) {
        self.limiter = limiter
        _form = StateObject(wrappedValue: FormState(draft: draft))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header

            if form.draft != nil {
                CustomProfileForm(limiter: limiter, draft: $form.draft) { form.isChoosingProfile = false }
            } else if form.isChoosingProfile || limiter.assignment == .unknown, limiter.device != nil {
                DevicePicker(
                    limiter: limiter,
                    openForm: { form.draft = $0.map(CustomProfileDraft.init(editing:)) ?? CustomProfileDraft() },
                    close: form.isChoosingProfile ? { form.isChoosingProfile = false } : nil)
            } else {
                content
            }

            footer
        }
        .padding(14)
        .frame(width: 320)
    }

    @ViewBuilder private var content: some View {
        switch limiter.assignment {
        case .automatic(let profile), .chosen(let profile):
            LevelCard(limiter: limiter, limit: limiter.limits[profile.id] ?? Limiter.defaultLimit)
            VolumeCard(limiter: limiter)
            if case .worstCase(let reason) = limiter.mode {
                PermissionNotice(reason: reason)
            }
            LimitCard(
                limiter: limiter, profile: profile,
                change: { form.isChoosingProfile = true },
                edit: { form.draft = CustomProfileDraft(editing: profile) })
        case .notLimited:
            Card {
                HStack {
                    Label("Not limiting this output", systemImage: "speaker.wave.2")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("Change") { form.isChoosingProfile = true }
                        .buttonStyle(.borderless)
                        .font(.callout)
                }
            }
            VolumeCard(limiter: limiter)
        case .unknown:
            EmptyView() // the picker is shown instead
        }
    }

    private var header: some View {
        HStack(spacing: 10) {
            Image(systemName: limiter.profile?.symbol ?? "speaker.wave.2.fill")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 32, height: 32)
                .background(Circle().fill(limiter.isEnabled ? Color.accentColor.gradient : Color.gray.gradient))

            VStack(alignment: .leading, spacing: 1) {
                Text(limiter.device?.name ?? "No output").font(.headline).lineLimit(1)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer()

            Toggle("Limit loudness", isOn: $limiter.isEnabled)
                .toggleStyle(.switch)
                .labelsHidden()
                .controlSize(.small)
                .help("Limit headphone loudness")
        }
    }

    private var subtitle: String {
        switch limiter.assignment {
        case .automatic(let profile), .chosen(let profile): profile.name
        case .notLimited: "Not limited"
        case .unknown: limiter.device == nil ? "" : "Unknown output"
        }
    }

    private var footer: some View {
        HStack {
            Spacer()
            Button {
                NSApp.terminate(nil)
            } label: {
                Label("Quit", systemImage: "power")
            }
            .buttonStyle(.borderless)
            .font(.caption)
        }
        .padding(.top, 2)
    }
}

// MARK: - Cards

struct Card<Content: View>: View {
    var tint: Color = .primary
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(12)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(tint.opacity(tint == .primary ? 0.06 : 0.14)))
    }
}

/// The listening level, shown like the iPhone's headphone level meter.
private struct LevelCard: View {
    @ObservedObject var limiter: Limiter
    let limit: Double

    private var isWorstCase: Bool { limiter.mode != .measuring }
    private var level: Double? { limiter.estimatedLevel }

    private var status: (text: String, color: Color) {
        guard let level else { return ("Silent", .secondary) }
        if isWorstCase { return ("Capped", .orange) }
        if level > limit + 0.5 { return ("Over limit", .red) }
        if level > limit - 5 { return ("Loud", .yellow) }
        return ("OK", .green)
    }

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    if isWorstCase, level != nil {
                        Text("≤").font(.system(size: 22, weight: .medium, design: .rounded)).foregroundStyle(.secondary)
                    }
                    Text(level.map { String(Int($0.rounded())) } ?? "––")
                        .font(.system(size: 40, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .contentTransition(.numericText())
                    Text("dB")
                        .font(.system(size: 17, weight: .medium, design: .rounded))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text(status.text)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(status.color)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(status.color.opacity(0.15)))
                }
                .animation(.smooth(duration: 0.25), value: level.map { Int($0.rounded()) })

                LevelMeter(level: level, limit: limit)

                HStack {
                    Text(isWorstCase ? "Worst case for a full-scale signal" : "Headphone audio level")
                    Spacer()
                    Text("Limit \(Int(limit)) dB")
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
        }
    }
}

/// Segmented bar from 40 to 110 dB: green below the limit − 5 dB, yellow up to the limit, red above it.
private struct LevelMeter: View {
    let level: Double?
    let limit: Double

    private static let range = 40.0...110.0
    private static let segments = 28

    private func fraction(_ value: Double) -> Double {
        (min(max(value, Self.range.lowerBound), Self.range.upperBound) - Self.range.lowerBound)
            / (Self.range.upperBound - Self.range.lowerBound)
    }

    private func color(forSegmentAt db: Double) -> Color {
        if db > limit { return .red }
        if db > limit - 5 { return .yellow }
        return .green
    }

    var body: some View {
        GeometryReader { geometry in
            let spacing = 2.0
            let width = (geometry.size.width - spacing * Double(Self.segments - 1)) / Double(Self.segments)
            let filled = level.map { fraction($0) * Double(Self.segments) } ?? 0

            ZStack(alignment: .leading) {
                HStack(spacing: spacing) {
                    ForEach(0..<Self.segments, id: \.self) { index in
                        let db = Self.range.lowerBound
                            + (Double(index) + 0.5) / Double(Self.segments) * (Self.range.upperBound - Self.range.lowerBound)
                        RoundedRectangle(cornerRadius: 2, style: .continuous)
                            .fill(Double(index) < filled.rounded() ? color(forSegmentAt: db) : Color.primary.opacity(0.1))
                            .frame(width: width)
                    }
                }

                // Limit marker
                Capsule()
                    .fill(Color.primary)
                    .frame(width: 2, height: geometry.size.height + 6)
                    .offset(x: fraction(limit) * geometry.size.width - 1)
            }
            .animation(.smooth(duration: 0.2), value: filled.rounded())
        }
        .frame(height: 16)
    }
}

private struct VolumeCard: View {
    @ObservedObject var limiter: Limiter

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Image(systemName: "speaker.fill").font(.caption).foregroundStyle(.secondary)
                    GeometryReader { geometry in
                        let width = geometry.size.width
                        ZStack(alignment: .leading) {
                            Capsule().fill(Color.primary.opacity(0.1))

                            // The range above the ceiling is off limits, like the iPhone's reduced maximum.
                            if let ceiling = limiter.maxVolumeFraction, ceiling < 1 {
                                UnevenRoundedRectangle(bottomTrailingRadius: 3, topTrailingRadius: 3)
                                    .fill(Color.orange.opacity(0.35))
                                    .frame(width: width * (1 - ceiling))
                                    .offset(x: width * ceiling)
                            }

                            Capsule()
                                .fill(Color.primary.opacity(0.75))
                                .frame(width: max(6, width * (limiter.volumeFraction ?? 0)))
                        }
                        .animation(.smooth(duration: 0.2), value: limiter.volumeFraction)
                        .animation(.smooth(duration: 0.2), value: limiter.maxVolumeFraction)
                    }
                    .frame(height: 6)
                    Image(systemName: "speaker.wave.3.fill").font(.caption).foregroundStyle(.secondary)
                    Text(gainText)
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .frame(width: 58, alignment: .trailing)
                }

                if let lastReduction = limiter.lastReduction {
                    Label(lastReduction, systemImage: "arrow.down.circle.fill")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private var gainText: String {
        guard let gain = limiter.gainDB else { return "–" }
        return gain.isFinite ? String(format: "%.1f dB", gain) : "−∞ dB"
    }
}

private struct PermissionNotice: View {
    let reason: String

    var body: some View {
        Card(tint: .orange) {
            VStack(alignment: .leading, spacing: 8) {
                Label(reason, systemImage: "exclamationmark.triangle.fill")
                    .font(.callout.weight(.medium))
                    .foregroundStyle(.orange)
                Text("Volume is capped for a worst-case signal until audio can be measured.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Button("Open Privacy Settings") {
                    if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AudioCapture") {
                        NSWorkspace.shared.open(url)
                    }
                }
                .controlSize(.small)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// Maximum level for the active headphones, plus calibration for those without published specs.
private struct LimitCard: View {
    @ObservedObject var limiter: Limiter
    let profile: HeadphoneProfile
    let change: () -> Void
    let edit: () -> Void

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Maximum level").font(.callout.weight(.medium))
                    Spacer()
                    Text("\(Int(limiter.limits[profile.id] ?? Limiter.defaultLimit)) dB")
                        .font(.callout.weight(.semibold).monospacedDigit())
                }

                Slider(value: rounded(\.limits, default: Limiter.defaultLimit), in: Limiter.limitRange)
                    .controlSize(.small)

                if profile.needsCalibration {
                    HStack(spacing: 8) {
                        Text("Calibration").font(.caption).foregroundStyle(.secondary)
                        Slider(value: rounded(\.offsets, default: 0), in: Limiter.offsetRange)
                            .controlSize(.mini)
                        Text(String(format: "%+.0f dB", limiter.offsets[profile.id] ?? 0))
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                            .frame(width: 42, alignment: .trailing)
                    }
                }

                HStack {
                    Button("Not \(profile.name)?", action: change)
                        .lineLimit(1)
                    Spacer()
                    if !profile.isBuiltIn {
                        Button("Edit", action: edit)
                    }
                }
                .buttonStyle(.borderless)
                .font(.caption)
            }
        }
    }

    /// Binds a slider to whole-dB values without drawing tick marks.
    private func rounded(
        _ keyPath: ReferenceWritableKeyPath<Limiter, [String: Double]>,
        default value: Double
    ) -> Binding<Double> {
        Binding(
            get: { limiter[keyPath: keyPath][profile.id] ?? value },
            set: { limiter[keyPath: keyPath][profile.id] = $0.rounded() })
    }
}

/// Shown once for an output that is not recognised: what is it?
private struct DevicePicker: View {
    @ObservedObject var limiter: Limiter
    /// Opens the custom headphones form: nil for a new profile, or the custom profile to edit.
    let openForm: (HeadphoneProfile?) -> Void
    /// Dismisses the picker without a choice; nil when a choice is required (unrecognised output).
    let close: (() -> Void)?

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("What is connected?").font(.callout.weight(.medium))
                    Spacer()
                    if let close {
                        Button("Cancel", action: close).buttonStyle(.borderless).font(.caption)
                    }
                }

                ForEach(limiter.allProfiles) { profile in
                    HStack(spacing: 6) {
                        choice(profile.name, symbol: profile.symbol) { choose(profile) }
                        if !profile.isBuiltIn {
                            Button { openForm(profile) } label: { Image(systemName: "pencil") }
                                .buttonStyle(.borderless)
                                .help("Edit \(profile.name)")
                        }
                    }
                }
                choice("Custom headphones…", symbol: "plus.circle") { openForm(nil) }
                Divider().padding(.vertical, 2)
                choice("Not headphones (don't limit)", symbol: "speaker.wave.2") { choose(nil) }
            }
        }
    }

    private func choose(_ profile: HeadphoneProfile?) {
        limiter.assign(profile)
        close?()
    }

    private func choice(_ title: String, symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: symbol).frame(width: 18).foregroundStyle(Color.accentColor)
                Text(title)
                Spacer()
                Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
            }
            .contentShape(Rectangle())
            .padding(.vertical, 5)
        }
        .buttonStyle(.plain)
    }
}
