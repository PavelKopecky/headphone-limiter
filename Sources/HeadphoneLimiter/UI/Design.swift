import AppKit
import SwiftUI

/// Layout, type and colour tokens of the popover (docs/DESIGN.md §2).
enum Design {
    // MARK: Layout (pt)

    static let popoverWidth: CGFloat = 300
    static let outerPadding: CGFloat = 14
    static let sectionSpacing: CGFloat = 12
    static let rowSpacing: CGFloat = 10
    /// Fixed width of the trailing value labels ("85 dB", "+2 dB").
    static let valueWidth: CGFloat = 52
    /// Limit and calibration rows.
    static let rowHeight: CGFloat = 22
    /// Between the calibration value and its stepper.
    static let stepperSpacing: CGFloat = 4

    static let headerHeight: CGFloat = 36
    static let headerSpacing: CGFloat = 10
    static let statusCircle: CGFloat = 30
    static let nameStackSpacing: CGFloat = 1
    /// Between the profile pop-up's value and its chevron.
    static let labelChevronSpacing: CGFloat = 3
    static let hoverPadding = EdgeInsets(top: 1, leading: 4, bottom: 1, trailing: 4)

    static let platterPadding: CGFloat = 12
    static let platterRadius: CGFloat = 14
    /// The hero digits' line box, fixed in every state.
    static let heroRowHeight: CGFloat = 52
    static let heroSpacing: CGFloat = 3
    static let heroToMeter: CGFloat = 10
    static let statusGlyphSlot: CGFloat = 22
    /// The status symbols' trailing side bearing at their 17 pt: the glyph moves right by it, so its ink ends with the
    /// meter.
    static let statusGlyphTrailingBearing: CGFloat = 1.5
    /// Height of the silent rest bar, which is two hero digits wide.
    static let restBarHeight: CGFloat = 5

    static let meterLaneHeight: CGFloat = 14
    static let segmentHeight: CGFloat = 8
    static let segmentGap: CGFloat = 2
    static let segmentRadius: CGFloat = 1.5
    /// 35 segments of 2 dB from 40 to 110 dB.
    static let meterRange = Double(DisplaySnapshot.levelFloor)...110.0
    static let meterSegments = 35
    static let markerWidth: CGFloat = 2

    static let gaugeTrackHeight: CGFloat = 4
    static let gaugeFillMinWidth: CGFloat = 4
    static let ceilingMarkerHeight: CGFloat = 12

    static let tileSpacing: CGFloat = 10
    static let tileContentSpacing: CGFloat = 6
    static let tileSymbolHeight: CGFloat = 24
    /// Above the symbol and below the title, inside the glass button's own 4 pt: a one-line tile is 72 pt high, a
    /// two-line one 86.
    static let tileVerticalInset: CGFloat = 10
    /// The catalogue chevron's distance from the tile's top and trailing edges.
    static let tileChevronInset: CGFloat = 8
    /// Extra target around the chevron of the suggestion tile.
    static let chevronHitInset: CGFloat = 6
    static let glassSpacing: CGFloat = 4

    static let formRowHeight: CGFloat = 32
    /// Between a form row's label, field and unit, and between Cancel and Save.
    static let formControlSpacing: CGFloat = 8
    static let formInset: CGFloat = 12
    static let numericFieldWidth: CGFloat = 64
    static let formUnitWidth: CGFloat = 58
    /// Where a borderless pop-up's text starts inside the button.
    static let popUpTextInset: CGFloat = 3
    /// Between a borderless pop-up's chevron and the button's trailing edge.
    static let popUpTrailingInset: CGFloat = 6
    static let fieldWellPadding = CGSize(width: 6, height: 3)
    static let fieldWellRadius: CGFloat = 6
    /// The keyboard focus ring around a field well, drawn outside it.
    static let focusRingWidth: CGFloat = 3
    static let resultRowHeight: CGFloat = 28

    // MARK: Shapes

    /// The level platter and the form group: concentric with the window, never below 14 pt.
    static let platterShape = ConcentricRectangle(corners: .concentric(minimum: .fixed(platterRadius)), isUniform: true)

    // MARK: Type

    static let heroNumber = Font.system(size: 44, weight: .semibold)
    static let heroUnit = Font.system(size: 17, weight: .medium)
    static let heroPrefix = Font.system(size: 26, weight: .regular)
    static let statusGlyph = Font.system(size: 17)
    static let statusCircleGlyph = Font.system(size: 14, weight: .semibold)
    static let mutedGlyph = Font.system(size: 28)
    static let rowGlyph = Font.system(size: 13)
    static let tileGlyph = Font.system(size: 20)
    static let tileLabel = Font.subheadline.weight(.medium)
    static let popUpChevron = Font.system(size: 8, weight: .semibold)
    static let tileChevron = Font.system(size: 9, weight: .semibold)
    static let formResult = Font.title3.weight(.semibold)

    private static let heroMetrics = {
        let font = NSFont.systemFont(ofSize: 44, weight: .semibold)
        return (capHeight: font.capHeight, ascender: font.ascender)
    }()
    /// Cap height of the hero digits, to centre the rest bar, the muted glyph and the status glyph on them.
    static let heroCapHeight = heroMetrics.capHeight
    /// The empty band between the hero line's top and the digits' caps, in whole points. The hero row overlaps the
    /// platter padding by this much, so the caps sit about the platter padding below its edge, like the meter above
    /// its bottom edge.
    static let heroTopTrim = (heroMetrics.ascender - heroMetrics.capHeight).rounded(.down)

    // MARK: Colour (system semantic colours only)

    static let zoneOK = Color.green
    static let zoneLoud = Color.yellow
    static let zoneOver = Color.red
    static let attention = Color.orange
    /// The Limit slider and calibration stepper while limiting is off; they still work.
    static let disabledControlOpacity = 0.5
    static let mutedFillOpacity = 0.3
    static let gaugeFill = HierarchicalShapeStyle.secondary
}

extension EnvironmentValues {
    /// Whether the panel is on screen with its backdrop. False from the moment it closes until it opens again.
    var panelIsPresented: Bool {
        get { self[PanelIsPresentedKey.self] }
        set { self[PanelIsPresentedKey.self] = newValue }
    }
}

private struct PanelIsPresentedKey: EnvironmentKey {
    static let defaultValue = true
}

extension View {
    /// The vibrant platter fill of the level platter and the form group. A vibrant fill blends with the panel's
    /// backdrop, which the first frame of an opening panel can lack, and it then draws black; so it is left out until
    /// the panel is presented.
    func platterBackground() -> some View {
        modifier(PlatterBackground())
    }
}

private struct PlatterBackground: ViewModifier {
    @Environment(\.panelIsPresented) private var isPresented

    func body(content: Content) -> some View {
        content.background(.fill.quaternary.opacity(isPresented ? 1 : 0), in: Design.platterShape)
    }
}

/// The animations of docs/DESIGN.md §2.6, each with its Reduce Motion form. Views animate only through the
/// modifiers below, which read the Reduce Motion setting.
@MainActor
enum Motion {
    /// The hero number rolling to a new value.
    case numeric
    /// Number, rest bar and muted glyph replacing each other.
    case heroSwap
    /// Limit and ceiling markers moving.
    case marker
    case gaugeFill
    /// The volume dropping after a backstop reduction.
    case gaugeDrop
    case statusCircle
    /// Main layout, form, tiles and header-only replacing each other.
    case mode
    /// Calibration row, permission button and form rows appearing.
    case row

    func animation(reduced: Bool) -> Animation {
        switch self {
        case .numeric: reduced ? .easeInOut(duration: 0.2) : .snappy(duration: 0.25)
        case .heroSwap, .row: reduced ? .easeInOut(duration: 0.2) : .smooth(duration: 0.25)
        case .marker: .smooth(duration: 0.2)
        case .gaugeFill: reduced ? .easeOut(duration: 0.15) : .smooth(duration: 0.2)
        case .gaugeDrop: reduced ? .easeOut(duration: 0.15) : .spring(duration: 0.3, bounce: 0.15)
        case .statusCircle: .smooth(duration: 0.25)
        case .mode: reduced ? .easeInOut(duration: 0.2) : .smooth(duration: 0.3)
        }
    }

    func transition(reduced: Bool) -> AnyTransition {
        guard !reduced else { return .opacity }
        return switch self {
        case .heroSwap, .mode: AnyTransition(.blurReplace)
        case .row: .opacity.combined(with: .move(edge: .top))
        case .numeric, .marker, .gaugeFill, .gaugeDrop, .statusCircle: .opacity
        }
    }
}

extension View {
    /// Animates changes of `value` with `motion`.
    func motion(_ motion: Motion, value: some Equatable) -> some View {
        modifier(MotionAnimation(motion: motion, value: value))
    }

    /// Inserts and removes this view with `motion`'s transition.
    func motionTransition(_ motion: Motion) -> some View {
        modifier(MotionTransition(motion: motion))
    }

    /// Materializes a glass control in and out, or leaves it to the enclosing opacity transition under Reduce Motion.
    func glassTransition() -> some View {
        modifier(GlassTransition())
    }

    /// Rolls the digits of a number to `value`, or cross-fades them under Reduce Motion.
    func numericTransition(_ value: Int) -> some View {
        modifier(NumericTransition(value: value))
    }

    /// Replaces an SF Symbol with the replace effect, or cross-fades it under Reduce Motion.
    func symbolReplaceTransition() -> some View {
        modifier(SymbolReplaceTransition())
    }

    /// Bounces an SF Symbol whenever `value` changes, except under Reduce Motion.
    func bounce(on value: Int) -> some View {
        modifier(Bounce(value: value))
    }

    /// Scales up and back whenever `trigger` changes, or blinks under Reduce Motion: the ceiling push-back.
    func pulse(on trigger: Int) -> some View {
        modifier(Pulse(trigger: trigger))
    }
}

private struct MotionAnimation<Value: Equatable>: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let motion: Motion
    let value: Value

    func body(content: Content) -> some View {
        content.animation(motion.animation(reduced: reduceMotion), value: value)
    }
}

private struct MotionTransition: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let motion: Motion

    func body(content: Content) -> some View {
        content.transition(motion.transition(reduced: reduceMotion))
    }
}

private struct GlassTransition: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content.glassEffectTransition(reduceMotion ? .identity : .materialize)
    }
}

private struct NumericTransition: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let value: Int

    func body(content: Content) -> some View {
        content
            .contentTransition(reduceMotion ? .opacity : .numericText(value: Double(value)))
            .motion(.numeric, value: value)
    }
}

private struct SymbolReplaceTransition: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content.contentTransition(reduceMotion ? .opacity : .symbolEffect(.replace))
    }
}

private struct Bounce: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let value: Int

    func body(content: Content) -> some View {
        content.symbolEffect(.bounce, value: reduceMotion ? 0 : value)
    }
}

private struct Pulse: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let trigger: Int

    func body(content: Content) -> some View {
        content.phaseAnimator([false, true], trigger: trigger) { content, peak in
            if reduceMotion {
                content.opacity(peak ? 0.25 : 1)
            } else {
                content.scaleEffect(peak ? 1.35 : 1)
            }
        } animation: { _ in
            // Each phase is one half of the 0.35 s (0.2 s under Reduce Motion) pulse.
            reduceMotion ? .linear(duration: 0.1) : .spring(duration: 0.175, bounce: 0.3)
        }
    }
}
