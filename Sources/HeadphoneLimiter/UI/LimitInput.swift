import AppKit
import SwiftUI

/// Changes the limit with the scroll wheel while the pointer is over this view's background: 1 dB per wheel notch,
/// or per 8 pt of trackpad scrolling. The event monitor lives only while the view is in a window.
struct LimitScrollMonitor: NSViewRepresentable {
    let limit: Int
    let actions: LimiterActions

    func makeNSView(context: Context) -> MonitorView {
        let view = MonitorView(mask: .scrollWheel)
        update(view)
        return view
    }

    func updateNSView(_ view: MonitorView, context: Context) {
        update(view)
    }

    private func update(_ view: MonitorView) {
        let limit = limit
        let actions = actions
        view.handler = { [unowned view] event in
            guard event.window === view.window,
                  view.bounds.contains(view.convert(event.locationInWindow, from: nil)),
                  let steps = view.scrollSteps(event)
            else { return false }

            if steps != 0 { actions.changeLimit(from: limit, to: limit + steps) }
            return true
        }
    }
}

/// ←/→ change the limit by 1 dB while the popover is key and no text field is being edited, and so do ↑/↓ while the
/// Limit slider has focus: the slider's own step is not a whole dB, so rounding would make them uneven.
struct LimitKeyMonitor: NSViewRepresentable {
    let limit: Int
    let sliderFocused: Bool
    let actions: LimiterActions

    private static let leftArrow: UInt16 = 123
    private static let rightArrow: UInt16 = 124
    private static let downArrow: UInt16 = 125
    private static let upArrow: UInt16 = 126

    func makeNSView(context: Context) -> MonitorView {
        let view = MonitorView(mask: .keyDown)
        update(view)
        return view
    }

    func updateNSView(_ view: MonitorView, context: Context) {
        update(view)
    }

    private func update(_ view: MonitorView) {
        let limit = limit
        let sliderFocused = sliderFocused
        let actions = actions
        view.handler = { [unowned view] event in
            guard let window = view.window, event.window === window, window.isKeyWindow,
                  !(window.firstResponder is NSText),
                  event.modifierFlags.intersection([.command, .option, .control, .shift]).isEmpty
            else { return false }

            switch event.keyCode {
            case Self.leftArrow: actions.changeLimit(from: limit, to: limit - 1)
            case Self.rightArrow: actions.changeLimit(from: limit, to: limit + 1)
            case Self.downArrow where sliderFocused: actions.changeLimit(from: limit, to: limit - 1)
            case Self.upArrow where sliderFocused: actions.changeLimit(from: limit, to: limit + 1)
            default: return false
            }
            return true
        }
    }
}

/// Runs a local event monitor while it is in a window. The handler returns true when it consumed the event.
final class MonitorView: NSView {
    var handler: (NSEvent) -> Bool = { _ in false }
    private let mask: NSEvent.EventTypeMask
    private var monitor: Any?
    /// Trackpad scrolling not yet turned into a step.
    private var scrollRemainder: CGFloat = 0

    /// Points of trackpad scrolling per step.
    private static let pointsPerStep: CGFloat = 8

    init(mask: NSEvent.EventTypeMask) {
        self.mask = mask
        super.init(frame: .zero)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not used")
    }

    override func viewDidMoveToWindow() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        scrollRemainder = 0
        guard window != nil else { return }

        monitor = NSEvent.addLocalMonitorForEvents(matching: mask) { [weak self] event in
            // Local monitors run on the main thread.
            let consumed = MainActor.assumeIsolated { self?.handler(event) ?? false }
            return consumed ? nil : event
        }
    }

    /// Whole steps in a scroll event, positive for fingers or wheel moving up or right, whatever the Natural Scrolling
    /// setting: one per wheel notch, or per 8 pt of trackpad scrolling accumulated within one gesture. Momentum after
    /// the fingers lift makes no steps, so a flick cannot carry the limit on. Nil for a wheel event that does not move.
    func scrollSteps(_ event: NSEvent) -> Int? {
        let content = abs(event.scrollingDeltaY) >= abs(event.scrollingDeltaX) ? event.scrollingDeltaY : -event.scrollingDeltaX
        // The deltas follow the content, which Natural Scrolling moves against the device.
        let delta = event.isDirectionInvertedFromDevice ? -content : content
        guard event.hasPreciseScrollingDeltas else {
            return delta == 0 ? nil : (delta > 0 ? 1 : -1)
        }

        guard event.momentumPhase.isEmpty else { return 0 }
        if event.phase == .began { scrollRemainder = 0 }
        scrollRemainder += delta
        let steps = Int(scrollRemainder / Self.pointsPerStep)
        scrollRemainder -= CGFloat(steps) * Self.pointsPerStep
        return steps
    }
}
