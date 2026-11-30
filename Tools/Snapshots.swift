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
        for appearance in appearances {
            for fixture in fixtures {
                let png = try render(popover(fixture), name: fixture.name, appearance: appearance.name, scale: 2)
                try png.write(to: output.appending(path: "\(fixture.name)-\(appearance.suffix)\(contrast).png"))
            }
            // 4× to inspect the glyph's shapes; 1× for its pixel-aligned variant on standard displays.
            for (scale, name) in [(4, "menu-bar"), (1, "menu-bar-1x")] {
                let png = try render(menuBarVariants, name: name, appearance: appearance.name, scale: scale)
                try png.write(to: output.appending(path: "\(name)-\(appearance.suffix)\(contrast).png"))
            }
        }
        print("Rendered \((fixtures.count + 2) * appearances.count) snapshots to \(output.path)")
    }

    /// The menu bar item above the popover.
    private static func popover(_ fixture: Fixture) -> some View {
        VStack(spacing: 0) {
            HStack {
                Spacer()
                MenuBarLabel(state: MenuBarState(fixture.snapshot))
            }
            .padding(.horizontal, 10)
            .frame(height: 24)
            .background(Color(nsColor: .underPageBackgroundColor))

            PopoverView(snapshot: fixture.snapshot, actions: NoActions(), ui: fixture.ui())
                .background(Color(nsColor: .windowBackgroundColor))
        }
    }

    /// Every menu bar variant, with a level, with its room blank, and without it.
    private static var menuBarVariants: some View {
        let variants: [MenuBarState] = [
            MenuBarState(variant: .active, level: .value(72)), MenuBarState(variant: .active, level: .value(104)),
            MenuBarState(variant: .active, level: .blank), MenuBarState(variant: .active, level: .none),
            MenuBarState(variant: .attention, level: .value(72)), MenuBarState(variant: .attention, level: .blank),
            MenuBarState(variant: .disabled, level: .none), MenuBarState(variant: .inactive, level: .none),
        ]
        return HStack(spacing: 16) {
            ForEach(variants.indices, id: \.self) { MenuBarLabel(state: variants[$0]) }
        }
        .padding(.horizontal, 10)
        .frame(height: 24)
        .background(Color(nsColor: .underPageBackgroundColor))
    }

    private static func render(
        _ view: some View, name fixtureName: String, appearance name: NSAppearance.Name, scale: Int
    ) throws -> Data {
        guard let appearance = NSAppearance(named: name) else { throw Failure("no appearance \(name.rawValue)") }

        // Images and pixel snapping resolve at the output's scale, not the screen's.
        let host = NSHostingView(rootView: view.environment(\.displayScale, CGFloat(scale)))
        host.appearance = appearance
        host.frame.size = host.fittingSize

        // A window that is never ordered in gives the view a window environment without showing anything.
        let window = NSWindow(contentRect: host.frame, styleMask: .borderless, backing: .buffered, defer: true)
        window.appearance = appearance
        window.contentView = host
        host.layoutSubtreeIfNeeded()

        guard let bitmap = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: Int(host.bounds.width) * scale, pixelsHigh: Int(host.bounds.height) * scale,
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
            bytesPerRow: 0, bitsPerPixel: 0)
        else { throw Failure("cannot allocate a bitmap for \(fixtureName)") }

        bitmap.size = host.bounds.size
        // Resolves dynamic system colours for this appearance while drawing.
        appearance.performAsCurrentDrawingAppearance {
            host.cacheDisplay(in: host.bounds, to: bitmap)
        }
        guard let png = bitmap.representation(using: .png, properties: [:]) else {
            throw Failure("cannot encode \(fixtureName)")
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

@MainActor
private struct Fixture {
    let name: String
    var snapshot: DisplaySnapshot
    /// Makes the popover's local state; a fresh one per render, as each popover owns its own.
    let ui: () -> PopoverUIState

    /// The base snapshot (state 1) with `change` applied.
    init(
        _ name: String, form: ProfileDraft? = nil, isCalibrating: Bool = false,
        _ change: (inout DisplaySnapshot) -> Void = { _ in }
    ) {
        self.name = name
        snapshot = base
        change(&snapshot)
        ui = { PopoverUIState(page: form.map { .form($0) } ?? .main, isCalibrating: isCalibrating) }
    }
}

private func preset(_ id: String) -> HeadphoneProfile {
    guard let profile = HeadphoneProfile.catalog.first(where: { $0.id == id }) else {
        preconditionFailure("No preset \(id)")
    }
    return profile
}

private func custom(_ name: String, _ spec: HeadphoneSpec) -> HeadphoneProfile {
    do {
        return try HeadphoneProfile(customID: "custom-\(name)", name: name, spec: spec)
    } catch {
        preconditionFailure("Invalid fixture spec for \(name)")
    }
}

private let myDT770 = custom("My DT 770", HeadphoneSpec(connection: .externalAmp, sensitivity: 96, impedance: 80, outputVoltage: 2))

/// State 1: wired headphones on the jack of an unknown Mac (the adaptive jack), measuring, under the limit.
private let base = DisplaySnapshot(
    deviceUID: "AppleHDAEngineOutput:1B,0,1,1:0", deviceName: "External Headphones", mode: .limiting(preset("dt770")), enabled: true, limit: 85, offset: 0,
    reading: .level(72, .ok), measurementIssue: nil, volume: 0.62, ceiling: 0.7, ceilingEngaged: false, reductionCount: 0,
    ceilingPushCount: 0, noVolumeControl: false, customProfiles: [myDT770], recentProfiles: [preset("airPodsPro2")],
    showMenuBarLevel: true, opensAtLogin: false, jack: MacJack.voltage(forModel: ""))

/// A draft with every field filled in.
@MainActor
private func draft(
    name: String, connection: HeadphoneSpec.Connection, unit: HeadphoneSpec.SensitivityUnit = .perMilliwatt,
    sensitivity: String = "", impedance: String = "", voltage: String = ""
) -> ProfileDraft {
    let draft = ProfileDraft()
    draft.name = name
    draft.connection = connection
    draft.unit = unit
    draft.sensitivity = sensitivity
    draft.impedance = impedance
    draft.voltage = voltage
    return draft
}

/// A draft whose Delete button is armed: it shows `Delete?`.
@MainActor
private func armed(_ draft: ProfileDraft) -> ProfileDraft {
    draft.armDelete()
    return draft
}

/// Named after the states in docs/DESIGN.md §5.
@MainActor
private let fixtures: [Fixture] = [
    Fixture("01-measuring"),
    Fixture("02-loud") { $0.reading = .level(83, .loud); $0.volume = 0.68 },
    // The lowest loud and over readings: the top lit segment reaches the yellow and the red band.
    Fixture("02-loud-edge") { $0.reading = .level(81, .loud); $0.volume = 0.66 },
    Fixture("03-over-limit") { $0.reading = .level(88, .over); $0.volume = 0.66; $0.reductionCount = 1 },
    Fixture("03-over-limit-edge") { $0.reading = .level(86, .over); $0.volume = 0.67; $0.reductionCount = 1 },
    // At volume 0, which a dB-reporting output reads as silent: no gauge fill.
    Fixture("04-silent") { $0.reading = .silent; $0.volume = 0 },
    Fixture("05-muted") { $0.reading = .muted },
    Fixture("06-ceiling-engaged") {
        $0.reading = .level(84, .loud)
        $0.volume = 0.7
        $0.ceilingEngaged = true
        $0.ceilingPushCount = 1
    },
    Fixture("07-waiting") { $0.reading = .bound(77) },
    // The volume kept at the loud-music ceiling: a full-scale signal would reach the limit + 6 dB.
    Fixture("07-waiting-at-ceiling") {
        $0.reading = .bound(91)
        $0.volume = 0.7
        $0.ceilingEngaged = true
    },
    // States 8 and 9 assume a full-scale signal: a lower ceiling than the loud-music one of the other states.
    Fixture("08-probably-denied") {
        $0.reading = .bound(77)
        $0.measurementIssue = .probablyDenied
        $0.volume = 0.5
        $0.ceiling = 0.55
    },
    Fixture("08-probably-denied-muted") {
        $0.reading = .muted
        $0.measurementIssue = .probablyDenied
        $0.volume = 0.5
        $0.ceiling = 0.55
    },
    Fixture("09-tap-error") {
        $0.reading = .bound(77)
        $0.measurementIssue = .tapError("The operation couldn’t be completed.")
        $0.volume = 0.5
        $0.ceiling = 0.55
    },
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
    // Capture is probably denied, but nothing depends on it with limiting off: no glyph, no button, no dot.
    Fixture("11-disabled-denied") {
        $0.enabled = false
        $0.reading = .bound(77)
        $0.measurementIssue = .probablyDenied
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
    Fixture("12-unknown-suggested-long") {
        $0.deviceName = "Studio3"
        $0.mode = .unknown(suggestion: preset("beats-studio3"))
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
        $0.deviceUID = nil
        $0.deviceName = nil
        $0.mode = .noDevice
        $0.reading = .silent
        $0.volume = nil
        $0.ceiling = nil
    },
    Fixture("15-form-new", form: ProfileDraft()),
    Fixture("15-form-valid", form: draft(name: "My DT 770", connection: .macJack, sensitivity: "96", impedance: "80")),
    Fixture(
        "15-form-invalid",
        form: draft(name: "My DT 770", connection: .externalAmp, sensitivity: "96", impedance: "2000", voltage: "2")),
    Fixture("15-form-edit", form: ProfileDraft(editing: myDT770)) { $0.mode = .limiting(myDT770) },
    Fixture("15-form-delete-armed", form: armed(ProfileDraft(editing: myDT770))) { $0.mode = .limiting(myDT770) },
    Fixture("15-form-duplicate", form: ProfileDraft(duplicating: preset("dt770"))),
    Fixture(
        "15-form-long-name",
        form: draft(
            name: "Beyerdynamic DT 1990 PRO with Analytical Pads", connection: .macJack, sensitivity: "94",
            impedance: "250")),
    Fixture("15-form-wireless", form: draft(name: "Studio Buds", connection: .wireless)),
    Fixture("15-form-unknown", form: ProfileDraft()) {
        $0.mode = .unknown(suggestion: nil)
        $0.reading = .silent
        $0.ceiling = nil
    },
    Fixture("16-calibrating", isCalibrating: true) {
        $0.deviceName = "AirPods Pro"
        $0.mode = .limiting(preset("airPodsPro2"))
        $0.offset = 0
        $0.recentProfiles = [preset("dt770")]
    },
    Fixture("16-calibrated") {
        $0.deviceName = "AirPods Pro"
        $0.mode = .limiting(preset("airPodsPro2"))
        $0.offset = -3
        $0.recentProfiles = [preset("dt770")]
    },
    Fixture("16-calibrated-denied") {
        $0.deviceName = "AirPods Pro"
        $0.mode = .limiting(preset("airPodsPro2"))
        $0.offset = 4
        $0.reading = .bound(81)
        $0.measurementIssue = .probablyDenied
        $0.volume = 0.5
        $0.ceiling = 0.55
    },
    Fixture("long-names") {
        $0.deviceName = "Scarlett 2i2 USB Headphone Output With A Long Name"
        let profile = custom("Beyerdynamic DT 1990 PRO with Analytical Pads", HeadphoneSpec(connection: .macJack, sensitivity: 94, impedance: 250))
        $0.mode = .limiting(profile)
        $0.customProfiles = [myDT770, profile]
    },
    Fixture("menu-bar-level-hidden") { $0.showMenuBarLevel = false },
    // Range ends. The lowest limit with the loudest calibration (125 dB at full scale) allows a −49 dB gain, which
    // the Bluetooth taper puts at 6 %; the highest limit with the quietest one (95 dB) puts the ceiling past full
    // volume, so it is never reached and loud music stays under the limit.
    Fixture("edge-limit-70") {
        $0.mode = .limiting(preset("airPodsPro2"))
        $0.limit = 70
        $0.offset = 15
        $0.reading = .silent
        $0.volume = 0.06
        $0.ceiling = 0.06
        $0.ceilingEngaged = true
    },
    // A sensitive IEM on the jack (130 dB/mW, 8 Ω: about 153 dB at full scale) at the lowest limit needs a gain below
    // the jack's range, so the ceiling is 0.
    Fixture("edge-ceiling-zero") {
        $0.mode = .limiting(custom("Sensitive IEM", HeadphoneSpec(connection: .macJack, sensitivity: 130, impedance: 8)))
        $0.limit = 70
        $0.reading = .silent
        $0.volume = 0
        $0.ceiling = 0
        $0.ceilingEngaged = true
    },
    Fixture("edge-limit-100") {
        $0.mode = .limiting(preset("airPodsPro2"))
        $0.limit = 100
        $0.offset = -15
        $0.reading = .level(92, .ok)
        $0.volume = 1
        $0.ceiling = 1
    },
    // A three-digit reading while limiting: a peak over the highest limit (110 dB at full scale), which the backstop
    // has just lowered.
    Fixture("edge-three-digits") {
        $0.deviceName = "AirPods Pro"
        $0.mode = .limiting(preset("airPodsPro2"))
        $0.limit = 100
        $0.reading = .level(104, .over)
        $0.volume = 0.78
        $0.ceiling = 0.86
        $0.reductionCount = 1
    },
    // Only an output that is not held under a ceiling gets this loud: limiting is off.
    Fixture("edge-bound-three-digits") {
        $0.mode = .limiting(preset("airPodsPro2"))
        $0.enabled = false
        $0.offset = 15
        $0.reading = .bound(121)
        $0.volume = 0.95
        $0.ceiling = nil
    },
]
