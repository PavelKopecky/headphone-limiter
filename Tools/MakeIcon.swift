// Renders the app icon (docs/DESIGN.md §11) into an .iconset folder.
//
//   swift Tools/MakeIcon.swift <outdir>
//
// writes <outdir>/AppIcon.iconset; `iconutil -c icns` turns it into AppIcon.icns.
// `./build.sh --icon` runs both steps into Resources/AppIcon.icns. Sizes of 64 px and up use the full geometry on a
// 1024 × 1024 canvas; 16 and 32 px use hand-tuned, pixel-aligned geometry.
// All coordinates are y-down.

import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

// MARK: - Palette

enum Palette {
    static let backgroundTop = rgb(0x2B3150)
    static let backgroundBottom = rgb(0x10131F)
    static let headphonesTop = rgb(0xFFFFFF)
    static let headphonesBottom = rgb(0xE1E5ED)
    static let headphonesOpacity: CGFloat = 0.92
    static let padTop = rgb(0xB4BBCB)
    static let padBottom = rgb(0x8E97AB)
    static let barBottom = rgb(0x2FD6B5)
    static let barTop = rgb(0x4AA8FF)
    static let ceiling = rgb(0xFFFFFF)
    static let ceilingGlow = rgb(0xFFFFFF, alpha: 0.35)
    static let rimTop = rgb(0xFFFFFF, alpha: 0.22)
    static let rimBottom = rgb(0xFFFFFF, alpha: 0.04)
    static let shadow = rgb(0x000000, alpha: 0.32)
    static let foregroundShadow = rgb(0x000000, alpha: 0.35)
}

// MARK: - Full geometry (1024 × 1024 canvas)

enum Full {
    static let canvas: CGFloat = 1024

    static let body = CGRect(x: 100, y: 100, width: 824, height: 824)
    static let bodyCornerRadius: CGFloat = 185
    static let shadowBlur: CGFloat = 24
    static let shadowOffsetY: CGFloat = 10
    static let rimWidth: CGFloat = 3
    static let foregroundShadowBlur: CGFloat = 18
    static let foregroundShadowOffsetY: CGFloat = 6

    static let headbandCenter = CGPoint(x: 512, y: 560)
    static let headbandRadius: CGFloat = 250
    static let headbandWidth: CGFloat = 70
    static let cupSize = CGSize(width: 132, height: 236)
    static let cupCornerRadius: CGFloat = 56
    static let cupCenters = [CGPoint(x: 262, y: 640), CGPoint(x: 762, y: 640)]
    /// The ear pad: the inner part of each cup, facing the meter.
    static let padWidth: CGFloat = 46

    static let barWidth: CGFloat = 44
    static let barGap: CGFloat = 18
    static let barBaseline: CGFloat = 760
    static let barHeights: [CGFloat] = [120, 200, 280, 200, 120]
    static let barClipY: CGFloat = 560
    static let clippedBarTopRadius: CGFloat = 6

    static let ceilingSize = CGSize(width: 320, height: 18)
    static let ceilingCenter = CGPoint(x: 512, y: 542)
    static let ceilingGlowBlur: CGFloat = 12
}

// MARK: - Hand-tuned small geometry (pixel units)

struct SmallGeometry {
    let pixels: CGFloat
    let body: CGRect
    let bodyCornerRadius: CGFloat
    let headbandCenter: CGPoint
    let headbandRadius: CGFloat
    let headbandWidth: CGFloat
    let cups: [CGRect]
    let bars: [CGRect]
    let ceiling: CGRect
}

enum Small {
    static let px32 = SmallGeometry(
        pixels: 32,
        body: CGRect(x: 3, y: 3, width: 26, height: 26),
        bodyCornerRadius: 5.85,
        headbandCenter: CGPoint(x: 16, y: 18),
        headbandRadius: 8,
        headbandWidth: 2,
        cups: [CGRect(x: 6, y: 16, width: 4, height: 8), CGRect(x: 22, y: 16, width: 4, height: 8)],
        bars: [CGRect(x: 12, y: 18, width: 2, height: 6), CGRect(x: 15, y: 18, width: 2, height: 6), CGRect(x: 18, y: 18, width: 2, height: 6)],
        ceiling: CGRect(x: 11, y: 15, width: 10, height: 2)
    )

    static let px16 = SmallGeometry(
        pixels: 16,
        body: CGRect(x: 1, y: 1, width: 14, height: 14),
        bodyCornerRadius: 3.15,
        headbandCenter: CGPoint(x: 8, y: 8.5),
        headbandRadius: 5,
        headbandWidth: 1,
        cups: [CGRect(x: 2, y: 8, width: 2, height: 4), CGRect(x: 12, y: 8, width: 2, height: 4)],
        bars: [CGRect(x: 5, y: 9, width: 1, height: 3), CGRect(x: 7, y: 9, width: 2, height: 3), CGRect(x: 10, y: 9, width: 1, height: 3)],
        ceiling: CGRect(x: 5, y: 6, width: 6, height: 2)
    )
}

// MARK: - Shapes

func rgb(_ hex: UInt32, alpha: CGFloat = 1) -> CGColor {
    CGColor(
        srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
        green: CGFloat((hex >> 8) & 0xFF) / 255,
        blue: CGFloat(hex & 0xFF) / 255,
        alpha: alpha
    )
}

/// Rounded rectangle with continuous curvature corners (the macOS icon squircle).
/// Each corner uses the published cubic approximation of Apple's continuous corner,
/// which extends 1.52866483 × radius along each edge.
func continuousRoundedRect(_ rect: CGRect, radius: CGFloat) -> CGPath {
    let extent: CGFloat = 1.52866483
    let r = min(radius, min(rect.width, rect.height) / 2 / extent)

    // (along the incoming edge from the corner, along the outgoing edge from the corner)
    let segments: [(end: CGPoint, c1: CGPoint?, c2: CGPoint?)] = [
        (CGPoint(x: 1.52866471, y: 0), nil, nil),
        (CGPoint(x: 0.66993427, y: 0.06549600), CGPoint(x: 1.08849323, y: 0), CGPoint(x: 0.86840689, y: 0)),
        (CGPoint(x: 0.63149399, y: 0.07491100), nil, nil),
        (CGPoint(x: 0.07491176, y: 0.63149399), CGPoint(x: 0.37282392, y: 0.16905899), CGPoint(x: 0.16906013, y: 0.37282401)),
        (CGPoint(x: 0, y: 1.52866483), CGPoint(x: 0, y: 0.86840701), CGPoint(x: 0, y: 1.08849299)),
    ]

    // Clockwise in y-down space: corner, direction back along the incoming edge, direction along the outgoing edge.
    let corners: [(corner: CGPoint, back: CGVector, out: CGVector)] = [
        (CGPoint(x: rect.maxX, y: rect.minY), CGVector(dx: -1, dy: 0), CGVector(dx: 0, dy: 1)),
        (CGPoint(x: rect.maxX, y: rect.maxY), CGVector(dx: 0, dy: -1), CGVector(dx: -1, dy: 0)),
        (CGPoint(x: rect.minX, y: rect.maxY), CGVector(dx: 1, dy: 0), CGVector(dx: 0, dy: -1)),
        (CGPoint(x: rect.minX, y: rect.minY), CGVector(dx: 0, dy: 1), CGVector(dx: 1, dy: 0)),
    ]

    let path = CGMutablePath()
    path.move(to: CGPoint(x: rect.minX + extent * r, y: rect.minY))

    for (corner, back, out) in corners {
        func point(_ p: CGPoint) -> CGPoint {
            CGPoint(
                x: corner.x + (p.x * back.dx + p.y * out.dx) * r,
                y: corner.y + (p.x * back.dy + p.y * out.dy) * r
            )
        }

        for segment in segments {
            if let c1 = segment.c1, let c2 = segment.c2 {
                path.addCurve(to: point(segment.end), control1: point(c1), control2: point(c2))
            } else {
                path.addLine(to: point(segment.end))
            }
        }
    }

    path.closeSubpath()
    return path
}

/// Rectangle with independent top and bottom corner radii.
func bar(_ rect: CGRect, topRadius: CGFloat, bottomRadius: CGFloat) -> CGPath {
    let top = min(topRadius, rect.width / 2, rect.height / 2)
    let bottom = min(bottomRadius, rect.width / 2, rect.height / 2)
    let path = CGMutablePath()
    path.move(to: CGPoint(x: rect.minX, y: rect.minY + top))
    path.addArc(tangent1End: CGPoint(x: rect.minX, y: rect.minY), tangent2End: CGPoint(x: rect.midX, y: rect.minY), radius: top)
    path.addArc(tangent1End: CGPoint(x: rect.maxX, y: rect.minY), tangent2End: CGPoint(x: rect.maxX, y: rect.midY), radius: top)
    path.addArc(tangent1End: CGPoint(x: rect.maxX, y: rect.maxY), tangent2End: CGPoint(x: rect.midX, y: rect.maxY), radius: bottom)
    path.addArc(tangent1End: CGPoint(x: rect.minX, y: rect.maxY), tangent2End: CGPoint(x: rect.minX, y: rect.midY), radius: bottom)
    path.closeSubpath()
    return path
}

func capsule(_ rect: CGRect) -> CGPath {
    let radius = min(rect.width, rect.height) / 2
    return CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
}

// MARK: - Layers

struct Layers {
    let context: CGContext
    /// Device pixels per drawing unit; shadow blur and offset are in device pixels.
    let scale: CGFloat

    func body(_ path: CGPath, shadowBlur: CGFloat, shadowOffsetY: CGFloat, rimWidth: CGFloat?) {
        let box = path.boundingBoxOfPath

        context.saveGState()
        context.setShadow(offset: CGSize(width: 0, height: -shadowOffsetY * scale), blur: shadowBlur * scale, color: Palette.shadow)
        context.addPath(path)
        context.setFillColor(Palette.backgroundBottom)
        context.fillPath()
        context.restoreGState()

        context.saveGState()
        context.addPath(path)
        context.clip()
        verticalGradient(from: Palette.backgroundTop, to: Palette.backgroundBottom, top: box.minY, bottom: box.maxY)

        // A hairline rim, bright at the top and fading down, like the edge of a glass tile.
        if let rimWidth {
            context.addPath(path)
            context.setLineWidth(rimWidth * 2)
            context.replacePathWithStrokedPath()
            context.clip()
            verticalGradient(from: Palette.rimTop, to: Palette.rimBottom, top: box.minY, bottom: box.maxY)
        }

        context.restoreGState()
    }

    /// `pads` are drawn inside the cups, in a darker tone, to split each cup into housing and ear pad.
    func headphones(center: CGPoint, radius: CGFloat, width: CGFloat, cups: [CGPath], pads: [CGPath] = []) {
        context.saveGState()
        context.setAlpha(Palette.headphonesOpacity)
        context.beginTransparencyLayer(auxiliaryInfo: nil)
        context.setFillColor(Palette.headphonesTop)
        context.setStrokeColor(Palette.headphonesTop)

        // The top half of the circle: 180° to 360° in y-down space.
        context.addArc(center: center, radius: radius, startAngle: .pi, endAngle: 2 * .pi, clockwise: false)
        context.setLineWidth(width)
        context.setLineCap(.round)
        context.strokePath()

        for cup in cups {
            context.addPath(cup)
        }

        context.fillPath()

        // Light falls from above: tint the opaque shape from white down to a cool grey.
        context.setBlendMode(.sourceIn)
        verticalGradient(
            from: Palette.headphonesTop,
            to: Palette.headphonesBottom,
            top: center.y - radius - width / 2,
            bottom: cups.map(\.boundingBoxOfPath.maxY).max() ?? center.y
        )

        context.setBlendMode(.normal)
        for pad in pads {
            context.saveGState()
            context.addPath(pad)
            context.clip()
            let box = pad.boundingBoxOfPath
            verticalGradient(from: Palette.padTop, to: Palette.padBottom, top: box.minY, bottom: box.maxY)
            context.restoreGState()
        }

        context.endTransparencyLayer()
        context.restoreGState()
    }

    /// Draws `content` as one group that casts a soft shadow onto the background.
    func raised(blur: CGFloat, offsetY: CGFloat, _ content: () -> Void) {
        context.saveGState()
        context.setShadow(offset: CGSize(width: 0, height: -offsetY * scale), blur: blur * scale, color: Palette.foregroundShadow)
        context.beginTransparencyLayer(auxiliaryInfo: nil)
        content()
        context.endTransparencyLayer()
        context.restoreGState()
    }

    func meterBar(_ path: CGPath) {
        let box = path.boundingBoxOfPath
        context.saveGState()
        context.addPath(path)
        context.clip()
        verticalGradient(from: Palette.barTop, to: Palette.barBottom, top: box.minY, bottom: box.maxY)
        context.restoreGState()
    }

    func ceiling(_ path: CGPath, glowBlur: CGFloat?) {
        context.saveGState()

        if let glowBlur {
            context.setShadow(offset: .zero, blur: glowBlur * scale, color: Palette.ceilingGlow)
        }

        context.addPath(path)
        context.setFillColor(Palette.ceiling)
        context.fillPath()
        context.restoreGState()
    }

    private func verticalGradient(from top: CGColor, to bottom: CGColor, top topY: CGFloat, bottom bottomY: CGFloat) {
        let gradient = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: [top, bottom] as CFArray, locations: [0, 1])!
        context.drawLinearGradient(gradient, start: CGPoint(x: 0, y: topY), end: CGPoint(x: 0, y: bottomY), options: [])
    }
}

// MARK: - Rendering

/// A transparent sRGB canvas of `pixels` × `pixels`, flipped to y-down and scaled so
/// that `units` drawing units span the whole canvas.
func render(pixels: Int, units: CGFloat, draw: (Layers) -> Void) -> CGImage {
    let context = CGContext(
        data: nil,
        width: pixels,
        height: pixels,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: CGColorSpace(name: CGColorSpace.sRGB)!,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!

    let scale = CGFloat(pixels) / units
    context.translateBy(x: 0, y: CGFloat(pixels))
    context.scaleBy(x: scale, y: -scale)
    draw(Layers(context: context, scale: scale))
    return context.makeImage()!
}

func renderFull(pixels: Int) -> CGImage {
    render(pixels: pixels, units: Full.canvas) { layers in
        layers.body(
            continuousRoundedRect(Full.body, radius: Full.bodyCornerRadius),
            shadowBlur: Full.shadowBlur,
            shadowOffsetY: Full.shadowOffsetY,
            rimWidth: Full.rimWidth
        )

        layers.raised(blur: Full.foregroundShadowBlur, offsetY: Full.foregroundShadowOffsetY) {
            let cups = Full.cupCenters.map { center in
                let rect = CGRect(
                    x: center.x - Full.cupSize.width / 2,
                    y: center.y - Full.cupSize.height / 2,
                    width: Full.cupSize.width,
                    height: Full.cupSize.height
                )
                return CGPath(roundedRect: rect, cornerWidth: Full.cupCornerRadius, cornerHeight: Full.cupCornerRadius, transform: nil)
            }

            // Pads on the inner side of each cup.
            let pads = cups.map { cup in
                let box = cup.boundingBoxOfPath
                let side = CGRect(
                    x: box.midX < Full.canvas / 2 ? box.maxX - Full.padWidth : box.minX, y: box.minY,
                    width: Full.padWidth, height: box.height)
                return cup.intersection(CGPath(rect: side, transform: nil))
            }
            layers.headphones(
                center: Full.headbandCenter, radius: Full.headbandRadius, width: Full.headbandWidth, cups: cups, pads: pads)

            let meterWidth = CGFloat(Full.barHeights.count) * Full.barWidth + CGFloat(Full.barHeights.count - 1) * Full.barGap
            let meterLeft = Full.canvas / 2 - meterWidth / 2

            for (index, height) in Full.barHeights.enumerated() {
                let top = max(Full.barBaseline - height, Full.barClipY)
                let rect = CGRect(
                    x: meterLeft + CGFloat(index) * (Full.barWidth + Full.barGap),
                    y: top,
                    width: Full.barWidth,
                    height: Full.barBaseline - top
                )
                let isClipped = Full.barBaseline - height <= Full.barClipY
                let full = Full.barWidth / 2
                layers.meterBar(bar(rect, topRadius: isClipped ? Full.clippedBarTopRadius : full, bottomRadius: full))
            }

            let ceiling = CGRect(
                x: Full.ceilingCenter.x - Full.ceilingSize.width / 2,
                y: Full.ceilingCenter.y - Full.ceilingSize.height / 2,
                width: Full.ceilingSize.width,
                height: Full.ceilingSize.height
            )
            layers.ceiling(capsule(ceiling), glowBlur: Full.ceilingGlowBlur)
        }
    }
}

func renderSmall(_ geometry: SmallGeometry) -> CGImage {
    render(pixels: Int(geometry.pixels), units: geometry.pixels) { layers in
        layers.body(
            continuousRoundedRect(geometry.body, radius: geometry.bodyCornerRadius),
            shadowBlur: geometry.pixels / 32,
            shadowOffsetY: geometry.pixels / 64,
            rimWidth: nil
        )
        layers.headphones(
            center: geometry.headbandCenter,
            radius: geometry.headbandRadius,
            width: geometry.headbandWidth,
            cups: geometry.cups.map(capsule)
        )

        for rect in geometry.bars {
            layers.meterBar(CGPath(rect: rect, transform: nil))
        }

        layers.ceiling(capsule(geometry.ceiling), glowBlur: nil)
    }
}

func writePNG(_ image: CGImage, to url: URL) {
    guard let destination = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else {
        fatalError("Cannot create \(url.path)")
    }

    CGImageDestinationAddImage(destination, image, nil)

    guard CGImageDestinationFinalize(destination) else {
        fatalError("Cannot write \(url.path)")
    }
}

// MARK: - Main

guard CommandLine.arguments.count == 2 else {
    FileHandle.standardError.write(Data("usage: swift Tools/MakeIcon.swift <outdir>\n".utf8))
    exit(64)
}

let iconset = URL(fileURLWithPath: CommandLine.arguments[1]).appendingPathComponent("AppIcon.iconset")
try? FileManager.default.removeItem(at: iconset)
try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)

let images: [Int: CGImage] = [
    16: renderSmall(Small.px16),
    32: renderSmall(Small.px32),
    64: renderFull(pixels: 64),
    128: renderFull(pixels: 128),
    256: renderFull(pixels: 256),
    512: renderFull(pixels: 512),
    1024: renderFull(pixels: 1024),
]

for points in [16, 32, 128, 256, 512] {
    writePNG(images[points]!, to: iconset.appendingPathComponent("icon_\(points)x\(points).png"))
    writePNG(images[points * 2]!, to: iconset.appendingPathComponent("icon_\(points)x\(points)@2x.png"))
}

print(iconset.path)
