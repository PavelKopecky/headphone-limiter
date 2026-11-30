import SwiftUI

// The gauge and Limit rows are rows of one Grid (docs/DESIGN.md §4.3–4.4): label or glyph, track or slider, value.
// The volume track and the Limit slider therefore start and end at the same x. The calibration row below them ends at
// the same trailing edge as the Limit value.

/// The device volume, read-only, with the ceiling the limiter holds it under (§4.3). The ceiling marker follows the
/// Limit slider live; that link is the explanation.
struct VolumeGauge: View {
    let volume: Double
    /// Highest allowed volume, 0…1; nil while nothing is enforced.
    let ceiling: Double?
    let engaged: Bool
    let pushCount: Int
    let muted: Bool
    /// The backstop just lowered the volume: the fill springs down.
    let dropping: Bool

    private static func percent(_ fraction: Double) -> Int { Int((fraction * 100).rounded()) }

    private var accessibilityValue: String {
        guard let ceiling else { return "\(Self.percent(volume)) percent" }
        return "\(Self.percent(volume)) percent, maximum \(Self.percent(ceiling)) percent"
    }

    var body: some View {
        GridRow {
            // The row's label, in the label column like "Limit" below it.
            Image(systemName: "speaker.fill")
                .font(Design.rowGlyph)
                .foregroundStyle(.secondary)
                // The glyph's own height would make the row taller than the marker.
                .frame(height: Design.ceilingMarkerHeight)
                .gridCellAnchor(.leading)
                .accessibilityHidden(true)

            GeometryReader { geometry in
                let width = geometry.size.width

                ZStack(alignment: .leading) {
                    // The Limit slider's track tone up to the ceiling, one step lighter above it: out of reach.
                    HStack(spacing: 0) {
                        Rectangle()
                            .fill(.fill)
                            .frame(width: width * (ceiling ?? 1))
                        Rectangle()
                            .fill(.fill.tertiary)
                    }
                    .frame(height: Design.gaugeTrackHeight)
                    .clipShape(Capsule())

                    // At least a capsule's width, so a low volume still rounds; none at volume 0.
                    Capsule()
                        .fill(Design.gaugeFill)
                        .frame(width: max(Design.gaugeFillMinWidth, width * volume), height: Design.gaugeTrackHeight)
                        .opacity(volume == 0 ? 0 : muted ? Design.mutedFillOpacity : 1)
                        .motion(dropping ? .gaugeDrop : .gaugeFill, value: volume)

                    if let ceiling {
                        Capsule()
                            .fill(engaged ? AnyShapeStyle(Design.attention) : AnyShapeStyle(.secondary))
                            .frame(width: Design.markerWidth, height: Design.ceilingMarkerHeight)
                            .pulse(on: pushCount)
                            .offset(x: min(max(width * ceiling - Design.markerWidth / 2, 0), width - Design.markerWidth))
                            .motionTransition(.marker)
                    }
                }
                .frame(width: width, height: Design.ceilingMarkerHeight)
                // Also fades the marker in and out as limiting turns on and off.
                .motion(.marker, value: ceiling)
            }
            .frame(height: Design.ceilingMarkerHeight)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Volume")
            .accessibilityValue(accessibilityValue)
        }
    }
}

/// "Limit", the whole-dB slider and its value (§4.4). While limiting is off, only the slider is dimmed: it still
/// works, and its labels stay legible.
struct LimitRow: View {
    let limit: Int
    let enabled: Bool
    let actions: LimiterActions
    /// The slider has keyboard focus, so ↑/↓ step it by 1 dB like ←/→ (`LimitKeyMonitor`).
    let sliderFocus: FocusState<Bool>.Binding

    var body: some View {
        GridRow {
            Text("Limit")
                .limitScrollTarget(limit: limit, actions: actions)
                .accessibilityHidden(true)

            Slider(
                value: Binding(get: { Double(limit) }, set: { actions.changeLimit(from: limit, to: Int($0.rounded())) }),
                in: Double(LimitPolicy.limitRange.lowerBound)...Double(LimitPolicy.limitRange.upperBound))
                .focused(sliderFocus)
                .opacity(enabled ? 1 : Design.disabledControlOpacity)
                .frame(height: Design.rowHeight)
                .limitScrollTarget(limit: limit, actions: actions)
                .accessibilityLabel("Limit")
                .accessibilityValue("\(limit) dB")
                .accessibilityAdjustableAction { direction in
                    switch direction {
                    case .increment: actions.changeLimit(from: limit, to: limit + 1)
                    case .decrement: actions.changeLimit(from: limit, to: limit - 1)
                    @unknown default: break
                    }
                }

            Text("\(limit) dB")
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .frame(width: Design.valueWidth, alignment: .trailing)
                .limitScrollTarget(limit: limit, actions: actions)
                .accessibilityHidden(true)
        }
    }
}

/// The calibration offset of a profile without published specs (§4.5): the glyph, then the value and its stepper at
/// the trailing edge, in the macOS order.
struct CalibrationRow: View {
    let offset: Int
    let enabled: Bool
    let actions: LimiterActions

    /// "+2 dB", "0 dB", "−2 dB" (with a minus sign, not a hyphen).
    private var text: String {
        offset > 0 ? "+\(offset) dB" : offset < 0 ? "\u{2212}\(-offset) dB" : "0 dB"
    }

    var body: some View {
        HStack(spacing: Design.stepperSpacing) {
            Image(systemName: "tuningfork")
                .font(Design.rowGlyph)
                .foregroundStyle(.secondary)
                .help("Calibration")
                .accessibilityHidden(true)

            Spacer(minLength: Design.rowSpacing)

            Text(text)
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)

            Stepper(
                "Calibration",
                value: Binding(
                    get: { offset },
                    set: { offset in
                        if offset == 0 { Haptics.alignment() }
                        actions.setOffset(offset)
                    }),
                in: LimitPolicy.offsetRange)
                .labelsHidden()
                .opacity(enabled ? 1 : Design.disabledControlOpacity)
                .tooltip("Calibration")
                .accessibilityValue(text)
        }
        .frame(minHeight: Design.rowHeight)
    }
}

/// The only action that fixes a denied System Audio Recording permission (§4.6).
struct PermissionButton: View {
    private static let settingsPane = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AudioCapture")

    var body: some View {
        Button {
            if let url = Self.settingsPane { NSWorkspace.shared.open(url) }
        } label: {
            Label("Allow Audio Recording…", systemImage: "waveform.badge.mic")
                // At its full size the symbol makes the label taller than a line, and the button 1.5 pt taller
                // than the large control size's 28.
                .imageScale(.small)
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.glassProminent)
        .controlSize(.large)
    }
}

extension LimiterActions {
    /// Sets the limit from any input (slider, keys, scroll wheel, VoiceOver), clamped to its range, with a haptic tick
    /// on every 5 dB.
    func changeLimit(from current: Int, to proposed: Int) {
        let limit = proposed.clamped(to: LimitPolicy.limitRange)
        guard limit != current else { return }
        if limit % 5 == 0 { Haptics.alignment() }
        setLimit(limit)
    }
}

@MainActor
enum Haptics {
    static func alignment() {
        NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .default)
    }
}

private extension View {
    /// Scrolling over this view, or the half gap around it, changes the limit.
    func limitScrollTarget(limit: Int, actions: LimiterActions) -> some View {
        background(LimitScrollMonitor(limit: limit, actions: actions).padding(.horizontal, -Design.rowSpacing / 2))
    }
}
