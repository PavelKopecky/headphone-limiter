import AppKit
import SwiftUI

/// The menu bar item: the capped-meter glyph for the state, plus the measured level when it is shown (§10). Both are
/// one image, because a menu bar extra's label cannot reserve the level's room with a layout.
struct MenuBarLabel: View {
    let state: MenuBarState

    var body: some View {
        Image(nsImage: MenuBarGlyph.image(state))
            .accessibilityLabel("Headphone Limiter")
            .accessibilityValue(state.level.value.map { "\($0) dB" } ?? "")
    }
}

/// The template image of the menu bar item: the app icon's motif, five meter bars under a ceiling line, and the level
/// text in the menu bar font. Drawn in code so it is sharp at every scale. Coordinates are in points, y down; the glyph
/// fills an 18 × 16 canvas, and a level widens it by the room of the widest level, `000 dB`, with the text
/// trailing-aligned in it. AppKit may run an image's drawing handler on any thread, so the drawing is nonisolated.
@MainActor
enum MenuBarGlyph {
    /// The ceiling line and the bars, which differ by display scale.
    private struct Geometry {
        let ceiling: NSRect
        /// Leading edges of bars 1–5.
        let barLeadings: [CGFloat]
        /// Tops of bars 1–5: the outer bars are short, the inner three stop flat just under the ceiling.
        let barTops: [CGFloat]
        /// Of the bars' rounded corners and, at most half its height, the ceiling's ends.
        let cornerRadius: CGFloat
    }

    /// 2× and up: half-point geometry lands on whole pixels.
    private nonisolated static let retina = Geometry(
        ceiling: NSRect(x: 1, y: 3, width: 16, height: 1.5), barLeadings: [1, 4.5, 8, 11.5, 15],
        barTops: [9.5, 5.5, 5.5, 5.5, 9.5], cornerRadius: 1)
    /// 1×: every edge on a whole pixel, with 1 px gaps, a 1 px ceiling and square corners, which would only blur.
    private nonisolated static let standard = Geometry(
        ceiling: NSRect(x: 2, y: 3, width: 14, height: 1), barLeadings: [2, 5, 8, 11, 14],
        barTops: [9, 5, 5, 5, 9], cornerRadius: 0)

    private nonisolated static let size = NSSize(width: 18, height: 16)
    private nonisolated static let barWidth: CGFloat = 2
    private nonisolated static let barBottom: CGFloat = 15
    private nonisolated static let dotCentre = NSPoint(x: 16, y: 2)
    private nonisolated static let dotRadius: CGFloat = 2
    private nonisolated static let slash = (from: NSPoint(x: 2, y: 1), to: NSPoint(x: 16, y: 15))
    private nonisolated static let slashWidth: CGFloat = 1.5
    /// Clear space around the attention dot and the slash, so they read apart from the glyph.
    private nonisolated static let knockout: CGFloat = 1.5
    private nonisolated static let slashGap: CGFloat = 1.25
    private nonisolated static let inactiveAlpha: CGFloat = 0.4
    /// Between the glyph's canvas and the level's room.
    private nonisolated static let levelSpacing: CGFloat = 4
    /// The level's cap height is centred on the glyph's ink, from the ceiling's top to the bars' bottom.
    private nonisolated static let levelCentre: CGFloat = 9
    private static let levelRoom = ceil(CTLineGetTypographicBounds(levelLine("000 dB"), nil, nil, nil))

    static func image(_ state: MenuBarState) -> NSImage {
        let text: String? = switch state.level {
        case .none, .blank: nil
        case .value(let level): "\(level) dB"
        }
        let width = state.level == .none ? size.width : size.width + levelSpacing + levelRoom
        let image = NSImage(size: NSSize(width: width, height: size.height), flipped: true) { [variant = state.variant] bounds in
            guard let context = NSGraphicsContext.current?.cgContext else { return false }
            draw(variant, text: text, in: bounds, context: context)
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = text.map { "Headphone Limiter, \($0)" } ?? "Headphone Limiter"
        return image
    }

    private nonisolated static func draw(_ variant: MenuBarState.Variant, text: String?, in bounds: NSRect, context: CGContext) {
        let scale = abs(context.userSpaceToDeviceSpaceTransform.a)
        let geometry = scale < 2 ? standard : retina
        context.setFillColor(NSColor.black.cgColor)
        context.setStrokeColor(NSColor.black.cgColor)
        if variant == .inactive { context.setAlpha(inactiveAlpha) }
        context.beginTransparencyLayer(auxiliaryInfo: nil)

        fillRoundedRect(context, geometry.ceiling, radius: min(geometry.cornerRadius, geometry.ceiling.height / 2))
        for (index, (leading, top)) in zip(geometry.barLeadings, geometry.barTops).enumerated() {
            let bar = NSRect(x: leading, y: top, width: barWidth, height: barBottom - top)
            fillRoundedRect(context, bar, radius: geometry.cornerRadius)
            if index > 0, index < geometry.barTops.count - 1 {
                // Flat tops: square off the rounded top corners.
                context.fill(NSRect(x: bar.minX, y: top, width: barWidth, height: geometry.cornerRadius))
            }
        }

        switch variant {
        case .attention:
            context.setBlendMode(.clear)
            context.fillEllipse(in: circle(dotCentre, radius: dotRadius + knockout))
            context.setBlendMode(.normal)
            context.fillEllipse(in: circle(dotCentre, radius: dotRadius))
        case .disabled:
            context.setLineCap(.round)
            context.setBlendMode(.clear)
            strokeSlash(context, width: slashWidth + 2 * slashGap)
            context.setBlendMode(.normal)
            strokeSlash(context, width: slashWidth)
        case .active, .inactive:
            break
        }

        if let text {
            let line = levelLine(text)
            let font = levelFont()
            let snap = { (value: CGFloat) in (value * scale).rounded() / scale }
            // Text draws y up; the canvas is y down.
            context.textMatrix = CGAffineTransform(scaleX: 1, y: -1)
            context.textPosition = CGPoint(
                x: snap(bounds.maxX - CTLineGetTypographicBounds(line, nil, nil, nil)),
                y: snap(levelCentre + font.capHeight / 2))
            CTLineDraw(line, context)
        }

        context.endTransparencyLayer()
    }

    /// The menu bar font, with digits of one width.
    private nonisolated static func levelFont() -> NSFont {
        NSFont.monospacedDigitSystemFont(ofSize: NSFont.menuBarFont(ofSize: 0).pointSize, weight: .regular)
    }

    /// The level set in `levelFont()`, in the context's fill colour, so the template mask takes it.
    private nonisolated static func levelLine(_ text: String) -> CTLine {
        let attributes: [NSAttributedString.Key: Any] = [
            .font: levelFont(),
            NSAttributedString.Key(kCTForegroundColorFromContextAttributeName as String): true,
        ]
        return CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: attributes))
    }

    private nonisolated static func fillRoundedRect(_ context: CGContext, _ rect: NSRect, radius: CGFloat) {
        context.addPath(CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil))
        context.fillPath()
    }

    private nonisolated static func circle(_ centre: NSPoint, radius: CGFloat) -> NSRect {
        NSRect(x: centre.x - radius, y: centre.y - radius, width: 2 * radius, height: 2 * radius)
    }

    private nonisolated static func strokeSlash(_ context: CGContext, width: CGFloat) {
        context.setLineWidth(width)
        context.move(to: slash.from)
        context.addLine(to: slash.to)
        context.strokePath()
    }
}
