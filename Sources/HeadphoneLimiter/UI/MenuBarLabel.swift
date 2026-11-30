import SwiftUI

/// The menu bar item: a glyph for the state, plus the measured level when it is shown.
struct MenuBarLabel: View {
    let state: MenuBarState

    private var symbol: String {
        switch state.variant {
        case .active, .inactive: "headphones"
        case .attention: "exclamationmark.triangle"
        case .disabled: "headphones.slash"
        }
    }

    var body: some View {
        Group {
            if let level = state.level {
                Label("\(level) dB", systemImage: symbol)
                    .labelStyle(.titleAndIcon)
                    .monospacedDigit()
            } else {
                Image(systemName: symbol)
            }
        }
        .opacity(state.variant == .inactive ? 0.4 : 1)
        .accessibilityLabel("Headphone Limiter")
        .accessibilityValue(state.level.map { "\($0) dB" } ?? "")
    }
}
