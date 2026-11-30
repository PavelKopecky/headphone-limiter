import SwiftUI

/// The hero reading and the segmented meter on the popover's only platter (docs/DESIGN.md §4.2). VoiceOver reads
/// it as one element, the status glyph's label included.
struct LevelPlatter: View {
    let reading: DisplaySnapshot.Reading
    let limit: Int
    let enabled: Bool
    let status: StatusGlyph.Kind
    let reductionCount: Int

    private var meterLevel: Int? {
        switch reading {
        case .level(let level, _), .bound(let level): level
        case .silent, .muted: nil
        }
    }

    /// Zone colours only for a measurement while limiting: a bound is not a verdict.
    private var meterZone: DisplaySnapshot.Zone? {
        if enabled, case .level(_, let zone) = reading { zone } else { nil }
    }

    private var accessibilityValue: String {
        let value = switch reading {
        case .level(let level, _) where enabled: "\(level) decibels, limit \(limit)"
        case .level(let level, _): "\(level) decibels"
        case .bound(let level): "At most \(level) decibels"
        case .silent: "Silent"
        case .muted: "Muted"
        }
        return status.label.map { "\(value), \($0)" } ?? value
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Design.heroToMeter) {
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                HeroReading(reading: reading, enabled: enabled)
                Spacer(minLength: 0)
                StatusGlyph(kind: status, reductionCount: reductionCount)
            }
            .frame(height: Design.heroRowHeight)
            .padding(.top, -Design.heroTopTrim)

            LevelMeter(level: meterLevel, zone: meterZone, limit: Double(limit), showsLimit: enabled)
                .motion(.marker, value: limit)
        }
        .padding(Design.platterPadding)
        .background(.fill.quaternary, in: Design.platterShape)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Headphone Level")
        .accessibilityValue(accessibilityValue)
        .accessibilityAddTraits(.updatesFrequently)
    }
}

/// `≤`, the number, the rest bar or the muted glyph, and `dB`, on one baseline that stays put in every state.
private struct HeroReading: View {
    let reading: DisplaySnapshot.Reading
    let enabled: Bool

    private enum Slot: Equatable {
        case number(Int, bound: Bool)
        case rest
        case muted
    }

    private var slot: Slot {
        switch reading {
        case .level(let level, _): .number(level, bound: false)
        case .bound(let level): .number(level, bound: true)
        case .silent: .rest
        case .muted: .muted
        }
    }

    /// Changes only when different content takes the slot or `≤` comes or goes, so that the digits roll instead.
    private var slotKind: Int {
        switch slot {
        case .number(_, bound: false): 0
        case .number(_, bound: true): 1
        case .rest: 2
        case .muted: 3
        }
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Design.heroSpacing) {
            switch slot {
            case .number(let level, let bound):
                HStack(alignment: .firstTextBaseline, spacing: Design.heroSpacing) {
                    if bound {
                        Text(verbatim: "≤")
                            .font(Design.heroPrefix)
                            .foregroundStyle(.secondary)
                            .motionTransition(.heroSwap)
                    }
                    Text(level, format: .number)
                        .font(Design.heroNumber)
                        .monospacedDigit()
                        .foregroundStyle(enabled && !bound ? .primary : .secondary)
                        .numericTransition(level)
                }
                .motionTransition(.heroSwap)
            case .rest:
                HeroPlaceholder {
                    Capsule()
                        .fill(.tertiary)
                        .frame(height: Design.restBarHeight)
                }
                .motionTransition(.heroSwap)
            case .muted:
                HeroPlaceholder {
                    Image(systemName: "speaker.slash.fill")
                        .font(Design.mutedGlyph)
                        .foregroundStyle(.secondary)
                        .fixedSize()
                }
                .motionTransition(.heroSwap)
            }

            if slot != .muted {
                Text(verbatim: "dB")
                    .font(Design.heroUnit)
                    .foregroundStyle(slot == .rest ? .tertiary : .secondary)
            }
        }
        .motion(.heroSwap, value: slotKind)
    }
}

/// Two hidden digits that hold the hero's baseline and a reading's width, so `dB` stays put, with `content` over
/// them, leading-aligned and centred on the digits' cap height.
private struct HeroPlaceholder<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        Text(verbatim: "00")
            .font(Design.heroNumber)
            .monospacedDigit()
            .hidden()
            .overlay(alignment: Alignment(horizontal: .leading, vertical: .firstTextBaseline)) {
                content.centredOnHeroDigits()
            }
    }
}

private extension View {
    /// Aligns the centre of this view with the middle of the hero digits' cap height, on a first-text-baseline row.
    func centredOnHeroDigits() -> some View {
        alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + Design.heroCapHeight / 2 }
    }
}

/// The trailing glyph of the hero row: attention (nothing to enforce with, or no measurement) over the over-limit
/// arrow. One image that stays in its 22 pt slot, centred on the digits and ending at the meter's trailing edge, so it
/// bounces on the reduction that shows it.
struct StatusGlyph: View {
    enum Kind: Equatable {
        case none
        case overLimit
        case attention(DisplaySnapshot.Attention)

        init(_ snapshot: DisplaySnapshot) {
            if let attention = snapshot.attention {
                self = .attention(attention)
            } else if snapshot.enabled, snapshot.reading.isOver {
                self = .overLimit
            } else {
                self = .none
            }
        }

        /// The tooltip and accessibility label.
        var label: String? {
            switch self {
            case .none: nil
            case .overLimit: "Over Limit"
            case .attention(.noVolumeControl): "No Volume Control"
            case .attention(.measurement(.probablyDenied)): "Audio Recording Not Allowed"
            case .attention(.measurement(.tapError)): "Audio Unavailable"
            }
        }

        /// The tap error's own description, for the pointer.
        var help: String? {
            if case .attention(.measurement(.tapError(let error))) = self { error } else { label }
        }
    }

    let kind: Kind
    let reductionCount: Int

    var body: some View {
        let attention = if case .attention = kind { true } else { false }

        Image(systemName: attention ? "exclamationmark.triangle.fill" : "arrow.down.circle.fill")
            .font(Design.statusGlyph)
            .symbolRenderingMode(.palette)
            .foregroundStyle(.white, attention ? Design.attention : Design.zoneOver)
            .symbolReplaceTransition()
            .bounce(on: reductionCount)
            .opacity(kind == .none ? 0 : 1)
            .help(kind.help ?? "")
            .offset(x: Design.statusGlyphTrailingBearing)
            .frame(width: Design.statusGlyphSlot, height: Design.statusGlyphSlot, alignment: .trailing)
            .centredOnHeroDigits()
            .motion(.heroSwap, value: kind)
    }
}

/// One Canvas: 35 segments from 40 to 110 dB and the limit marker. The segment that holds the level is the top lit
/// one. With a zone, each lit segment takes the zone of the highest level it shows: its upper edge, or, in the top
/// one, the reading's zone, so the top segment always matches the reading. Without one (a bound, or limiting off) lit
/// segments are neutral. The lit count follows the level instantly; the limit (marker and bands) animates. Edges fall
/// on whole device pixels.
struct LevelMeter: View, Animatable {
    @Environment(\.displayScale) private var displayScale
    let level: Int?
    /// The reading's zone, for the top lit segment; nil for neutral segments.
    let zone: DisplaySnapshot.Zone?
    var limit: Double
    let showsLimit: Bool

    nonisolated var animatableData: Double {
        get { limit }
        set { limit = newValue }
    }

    private static func fraction(_ db: Double) -> Double {
        let range = Design.meterRange
        return (min(max(db, range.lowerBound), range.upperBound) - range.lowerBound) / (range.upperBound - range.lowerBound)
    }

    /// dB per segment.
    private static let span = (Design.meterRange.upperBound - Design.meterRange.lowerBound) / Double(Design.meterSegments)

    /// Segments up to and including the one that holds the level.
    private var litCount: Int {
        guard let level, Double(level) > Design.meterRange.lowerBound else { return 0 }
        let holding = Int(((Double(level) - Design.meterRange.lowerBound) / Self.span).rounded(.down))
        return min(holding + 1, Design.meterSegments)
    }

    private func color(ofSegment index: Int, top: Bool, zone: DisplaySnapshot.Zone) -> Color {
        let upperEdge = Design.meterRange.lowerBound + Double(index + 1) * Self.span
        return switch top ? zone : LimitPolicy.zone(level: upperEdge, limit: Int(limit.rounded())) {
        case .ok: Design.zoneOK
        case .loud: Design.zoneLoud
        case .over: Design.zoneOver
        }
    }

    var body: some View {
        Canvas { context, size in
            let count = Design.meterSegments
            let gap = Design.segmentGap
            let pitch = (size.width + gap) / CGFloat(count)
            let top = (size.height - Design.segmentHeight) / 2
            let lit = litCount

            for index in 0..<count {
                let leading = snapped(CGFloat(index) * pitch)
                let trailing = snapped(CGFloat(index + 1) * pitch) - gap
                let rect = CGRect(x: leading, y: top, width: trailing - leading, height: Design.segmentHeight)
                let segment = Path(roundedRect: rect, cornerRadius: Design.segmentRadius, style: .continuous)
                if index >= lit {
                    context.fill(segment, with: .style(.fill.tertiary))
                } else if let zone {
                    context.fill(segment, with: .color(color(ofSegment: index, top: index == lit - 1, zone: zone)))
                } else {
                    context.fill(segment, with: .style(.secondary))
                }
            }

            guard showsLimit else { return }
            let x = snapped(min(max(Self.fraction(limit) * size.width - Design.markerWidth / 2, 0), size.width - Design.markerWidth))
            let marker = CGRect(x: x, y: 0, width: Design.markerWidth, height: size.height)
            context.fill(Path(roundedRect: marker, cornerRadius: Design.markerWidth / 2), with: .style(.primary))
        }
        .frame(height: Design.meterLaneHeight)
    }

    /// Rounds an x position to the nearest device pixel.
    private func snapped(_ x: CGFloat) -> CGFloat {
        (x * displayScale).rounded() / displayScale
    }
}
