// Renders the README banner: the app icon beside the name, on the icon's own background (docs/DESIGN.md §11).
// 1280 × 640 pt at 2×, which also fits GitHub's social preview.
//
//   swift Tools/MakeBanner.swift <output.png>
//
// Reads the icon from Resources/AppIcon.icns, so run it from the repository root after `./build.sh --icon`.

import AppKit
import CoreGraphics
import CoreText
import ImageIO
import UniformTypeIdentifiers

let size = CGSize(width: 1280, height: 640)
let scale: CGFloat = 2
let backgroundTop = CGColor(srgbRed: 0x2B / 255, green: 0x31 / 255, blue: 0x50 / 255, alpha: 1)
let backgroundBottom = CGColor(srgbRed: 0x10 / 255, green: 0x13 / 255, blue: 0x1F / 255, alpha: 1)
let iconSide: CGFloat = 320
let iconToText: CGFloat = 56
let titleSize: CGFloat = 80
let subtitleSize: CGFloat = 32
let titleToSubtitle: CGFloat = 18

guard CommandLine.arguments.count == 2 else {
    FileHandle.standardError.write(Data("usage: swift Tools/MakeBanner.swift <output.png>\n".utf8))
    exit(1)
}

/// The largest representation in the icon file.
func loadIcon() -> CGImage {
    let url = URL(fileURLWithPath: "Resources/AppIcon.icns")
    guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { fatalError("cannot read \(url.path)") }

    let images = (0..<CGImageSourceGetCount(source)).compactMap { CGImageSourceCreateImageAtIndex(source, $0, nil) }
    guard let largest = images.max(by: { $0.width < $1.width }) else { fatalError("no images in \(url.path)") }
    return largest
}

let titleFont = NSFont.systemFont(ofSize: titleSize, weight: .semibold)
let subtitleFont = NSFont.systemFont(ofSize: subtitleSize, weight: .regular)

func line(_ text: String, font: NSFont, alpha: CGFloat) -> CTLine {
    let attributes: [NSAttributedString.Key: Any] = [
        .font: font,
        NSAttributedString.Key(kCTForegroundColorAttributeName as String): CGColor(gray: 1, alpha: alpha),
    ]
    return CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: attributes))
}

func width(of line: CTLine) -> CGFloat {
    CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil))
}

guard let context = CGContext(
    data: nil, width: Int(size.width * scale), height: Int(size.height * scale), bitsPerComponent: 8, bytesPerRow: 0,
    space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
else { fatalError("cannot create the bitmap") }
context.scaleBy(x: scale, y: scale)

// CoreGraphics is y-up: the top colour goes at maxY.
let gradient = CGGradient(colorsSpace: nil, colors: [backgroundBottom, backgroundTop] as CFArray, locations: [0, 1])!
context.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: 0, y: size.height), options: [])

let title = line("Headphone Limiter", font: titleFont, alpha: 1)
let subtitle = line("A volume limit for your headphones, in dB", font: subtitleFont, alpha: 0.6)
let textWidth = max(width(of: title), width(of: subtitle))
let left = ((size.width - iconSide - iconToText - textWidth) / 2).rounded()

context.interpolationQuality = .high
context.draw(loadIcon(), in: CGRect(x: left, y: (size.height - iconSide) / 2, width: iconSide, height: iconSide))

// From the title's cap height to the subtitle's baseline, centred on the icon.
let block = titleFont.capHeight + titleToSubtitle + subtitleFont.ascender
let subtitleBaseline = ((size.height - block) / 2).rounded()
let textX = left + iconSide + iconToText
context.textPosition = CGPoint(x: textX, y: subtitleBaseline)
CTLineDraw(subtitle, context)
context.textPosition = CGPoint(x: textX, y: subtitleBaseline + subtitleFont.ascender + titleToSubtitle)
CTLineDraw(title, context)

guard let image = context.makeImage(),
      let destination = CGImageDestinationCreateWithURL(
        URL(fileURLWithPath: CommandLine.arguments[1]) as CFURL, UTType.png.identifier as CFString, 1, nil)
else { fatalError("cannot write \(CommandLine.arguments[1])") }
CGImageDestinationAddImage(destination, image, nil)
guard CGImageDestinationFinalize(destination) else { fatalError("cannot write \(CommandLine.arguments[1])") }
