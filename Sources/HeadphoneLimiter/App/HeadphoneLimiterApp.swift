import Security
import SwiftUI

@main
struct HeadphoneLimiterApp: App {
    @NSApplicationDelegateAdaptor private var appDelegate: AppDelegate

    var body: some Scene {
        MenuBarExtra {
            LivePopover(display: appDelegate.limiter.display, actions: appDelegate.limiter)
        } label: {
            LiveMenuBarLabel(state: appDelegate.limiter.menuBar)
        }
        .menuBarExtraStyle(.window)
    }
}

/// Owns the engine: started once the app has launched, torn down before it quits.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let limiter = Limiter(jack: MacJack.voltage(forModel: hardwareModel()), codeRequirement: designatedRequirement())

    func applicationDidFinishLaunching(_ notification: Notification) {
        limiter.start()
    }

    func applicationWillTerminate(_ notification: Notification) {
        limiter.stop()
    }
}

/// The popover, fed by the engine's published snapshot. Its local state resets whenever it closes.
private struct LivePopover: View {
    @ObservedObject var display: ValueStore<DisplaySnapshot>
    let actions: LimiterActions
    @StateObject private var ui = PopoverUIState(isPresented: false)

    var body: some View {
        PopoverView(snapshot: display.value, actions: actions, ui: ui)
            .background(
                PanelKeyObserver { isKey in
                    ui.isPresented = isKey
                    if isKey {
                        actions.popoverDidAppear()
                    } else {
                        actions.popoverDidDisappear()
                        ui.reset()
                    }
                })
    }
}

/// Reports when the menu bar panel opens and closes. The panel's window is created once and ordered out when it
/// closes, and SwiftUI does not guarantee `onAppear`/`onDisappear` for every presentation of it. The window becomes
/// key when the panel opens and resigns key when it closes, so its key status is followed instead.
private struct PanelKeyObserver: NSViewRepresentable {
    let onChange: @MainActor (Bool) -> Void

    func makeNSView(context: Context) -> ObserverView {
        let view = ObserverView()
        view.onChange = onChange
        return view
    }

    func updateNSView(_ view: ObserverView, context: Context) {
        view.onChange = onChange
    }

    final class ObserverView: NSView {
        var onChange: (@MainActor (Bool) -> Void)?
        private var isKey = false

        override func viewWillMove(toWindow newWindow: NSWindow?) {
            NotificationCenter.default.removeObserver(self)
        }

        override func viewDidMoveToWindow() {
            if let window {
                for name in [NSWindow.didBecomeKeyNotification, NSWindow.didResignKeyNotification] {
                    NotificationCenter.default.addObserver(self, selector: #selector(keyChanged), name: name, object: window)
                }
            }
            keyChanged()
        }

        @objc private func keyChanged() {
            let isKey = window?.isKeyWindow ?? false
            guard isKey != self.isKey else { return }
            self.isKey = isKey
            onChange?(isKey)
        }
    }
}

/// The menu bar item; it observes only the throttled menu bar state, never the 10 Hz snapshot.
private struct LiveMenuBarLabel: View {
    @ObservedObject var state: ValueStore<MenuBarState>

    var body: some View {
        MenuBarLabel(state: state.value)
    }
}

/// The `hw.model` sysctl, e.g. "Mac14,2"; empty if it cannot be read.
private func hardwareModel() -> String {
    var size = 0
    guard sysctlbyname("hw.model", nil, &size, nil, 0) == 0, size > 0 else { return "" }

    var bytes = [UInt8](repeating: 0, count: size)
    guard sysctlbyname("hw.model", &bytes, &size, nil, 0) == 0 else { return "" }
    return String(decoding: bytes.prefix { $0 != 0 }, as: UTF8.self)
}

/// The running code's designated requirement, as text; nil if it cannot be read. System Audio Recording consent is
/// stored against it: a stable signing identity keeps it across builds, and an ad hoc build's is its own cdhash.
private func designatedRequirement() -> String? {
    var code: SecCode?
    var staticCode: SecStaticCode?
    var requirement: SecRequirement?
    var text: CFString?
    guard SecCodeCopySelf([], &code) == errSecSuccess, let code,
          SecCodeCopyStaticCode(code, [], &staticCode) == errSecSuccess, let staticCode,
          SecCodeCopyDesignatedRequirement(staticCode, [], &requirement) == errSecSuccess, let requirement,
          SecRequirementCopyString(requirement, [], &text) == errSecSuccess, let text
    else { return nil }
    return text as String
}
