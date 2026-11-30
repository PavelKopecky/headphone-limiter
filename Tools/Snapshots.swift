// Renders every popover state of docs/DESIGN.md §5 from fixtures to PNG, without the audio engine: `snapshots.sh`
// compiles this file with Sources/HeadphoneLimiter/{Model,Catalog,UI} only, so `Limiter` and `LoudnessTap` are not
// even linked. Each image shows the menu bar item above the popover, at 2×, in light and dark, over a
// window-background stand-in for the popover's glass.
//
// Apps cannot create the Increase Contrast appearances, so contrast follows the system setting: with Increase Contrast
// on (System Settings › Accessibility › Display), the files get a "-contrast" suffix. Rendering happens in a window
// that is never shown and so never key, so controls draw in their inactive-window colours.
//
//   snapshots <output directory>

import AppKit
import SwiftUI

@main
@MainActor
enum Snapshots {
    static func main() throws {
        guard CommandLine.arguments.count == 2 else {
            throw Failure("usage: snapshots <output directory>")
        }

        let output = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
        try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
        NSApplication.shared.setActivationPolicy(.prohibited)

        let contrast = NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast ? "-contrast" : ""
        let appearances: [(suffix: String, name: NSAppearance.Name)] = [("light", .aqua), ("dark", .darkAqua)]
        for fixture in fixtures {
            for appearance in appearances {
                let png = try render(fixture, appearance: appearance.name)
                try png.write(to: output.appending(path: "\(fixture.name)-\(appearance.suffix)\(contrast).png"))
            }
        }
        print("Rendered \(fixtures.count * appearances.count) snapshots to \(output.path)")
    }

    private static func render(_ fixture: Fixture, appearance name: NSAppearance.Name) throws -> Data {
        guard let appearance = NSAppearance(named: name) else { throw Failure("no appearance \(name.rawValue)") }

        let view = VStack(spacing: 0) {
            HStack {
                Spacer()
                MenuBarLabel(state: MenuBarState(fixture.snapshot))
            }
            .padding(.horizontal, 10)
            .frame(height: 24)
            .background(Color(nsColor: .underPageBackgroundColor))

            PopoverView(snapshot: fixture.snapshot, actions: NoActions(), draft: fixture.draft)
                .background(Color(nsColor: .windowBackgroundColor))
        }
        let host = NSHostingView(rootView: view)
        host.appearance = appearance
        host.frame.size = host.fittingSize

        // A window that is never ordered in gives the view a window environment without showing anything.
        let window = NSWindow(contentRect: host.frame, styleMask: .borderless, backing: .buffered, defer: true)
        window.appearance = appearance
        window.contentView = host
        host.layoutSubtreeIfNeeded()

        let scale = 2
        guard let bitmap = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: Int(host.bounds.width) * scale, pixelsHigh: Int(host.bounds.height) * scale,
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
            bytesPerRow: 0, bitsPerPixel: 0)
        else { throw Failure("cannot allocate a bitmap for \(fixture.name)") }

        bitmap.size = host.bounds.size
        // Resolves dynamic system colours for this appearance while drawing.
        appearance.performAsCurrentDrawingAppearance {
            host.cacheDisplay(in: host.bounds, to: bitmap)
        }
        guard let png = bitmap.representation(using: .png, properties: [:]) else {
            throw Failure("cannot encode \(fixture.name)")
        }
        return png
    }
}

private struct Failure: Error, CustomStringConvertible {
    let description: String

    init(_ description: String) {
        self.description = description
    }
}

/// Views call back through this; the snapshots ignore every action.
@MainActor
private final class NoActions: LimiterActions {
    func setEnabled(_ enabled: Bool) {}
    func setLimit(_ limit: Int) {}
    func setOffset(_ offset: Int) {}
    func assign(_ profile: HeadphoneProfile?) {}
    func saveCustomProfile(_ profile: HeadphoneProfile) {}
    func deleteCustomProfile(id: String) {}
    func setShowMenuBarLevel(_ show: Bool) {}
    func setOpensAtLogin(_ open: Bool) {}
    func popoverDidAppear() {}
    func popoverDidDisappear() {}
}

// MARK: - Fixtures

private struct Fixture {
    let name: String
    var snapshot: DisplaySnapshot
    var draft: CustomProfileDraft?

    /// The base snapshot (state 1) with `change` applied.
    init(_ name: String, draft: CustomProfileDraft? = nil, _ change: (inout DisplaySnapshot) -> Void = { _ in }) {
        self.name = name
        snapshot = base
        change(&snapshot)
        self.draft = draft
    }
}

private func preset(_ id: String) -> HeadphoneProfile {
    guard let profile = HeadphoneProfile.catalog.first(where: { $0.id == id }) else {
        preconditionFailure("No preset \(id)")
    }
    return profile
}

/// State 1: wired headphones on the jack of an unknown Mac (the adaptive jack), measuring, under the limit.
private let base = DisplaySnapshot(
    deviceName: "External Headphones", mode: .limiting(preset("dt770")), enabled: true, limit: 85, offset: 0,
    reading: .level(72, .ok), volume: 0.62, ceiling: 0.7, ceilingEngaged: false, reductionCount: 0,
    ceilingPushCount: 0, noVolumeControl: false, customProfiles: [], recentProfiles: [preset("airPodsPro2")],
    showMenuBarLevel: true, opensAtLogin: false, jack: MacJack.voltage(forModel: ""))

/// Named after the states in docs/DESIGN.md §5.
private let fixtures: [Fixture] = [
    Fixture("01-measuring"),
    Fixture("02-loud") { $0.reading = .level(83, .loud); $0.volume = 0.68 },
    Fixture("03-over-limit") { $0.reading = .level(88, .over); $0.reductionCount = 1 },
    Fixture("04-silent") { $0.reading = .silent },
    Fixture("05-muted") { $0.reading = .muted },
    Fixture("06-ceiling-engaged") {
        $0.reading = .level(84, .loud)
        $0.volume = 0.7
        $0.ceilingEngaged = true
        $0.ceilingPushCount = 1
    },
    Fixture("07-waiting") { $0.reading = .bound(77, cause: .waiting) },
    Fixture("08-probably-denied") { $0.reading = .bound(77, cause: .probablyDenied) },
    Fixture("09-tap-error") { $0.reading = .bound(77, cause: .tapError("The operation couldn’t be completed.")) },
    Fixture("10-no-volume-control") {
        $0.deviceName = "USB Audio DAC"
        $0.volume = nil
        $0.ceiling = nil
        $0.noVolumeControl = true
    },
    Fixture("11-disabled") {
        $0.enabled = false
        $0.ceiling = nil
    },
    Fixture("12-unknown") {
        $0.mode = .unknown(suggestion: nil)
        $0.reading = .silent
        $0.ceiling = nil
    },
    Fixture("12-unknown-suggested") {
        $0.deviceName = "AirPods Pro"
        $0.mode = .unknown(suggestion: preset("airpods-pro-3"))
        $0.reading = .silent
        $0.ceiling = nil
    },
    Fixture("13-not-limited") {
        $0.deviceName = "MacBook Pro Speakers"
        $0.mode = .notLimited
        $0.reading = .silent
        $0.ceiling = nil
    },
    Fixture("14-no-output") {
        $0.deviceName = nil
        $0.mode = .noDevice
        $0.reading = .silent
        $0.volume = nil
        $0.ceiling = nil
    },
    Fixture("15-custom-form", draft: CustomProfileDraft()),
    Fixture("16-calibrating") {
        $0.deviceName = "AirPods Pro"
        $0.mode = .limiting(preset("airPodsPro2"))
        $0.offset = -3
        $0.recentProfiles = [preset("dt770")]
    },
]
