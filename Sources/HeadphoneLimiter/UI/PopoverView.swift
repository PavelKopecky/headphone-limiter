import SwiftUI

/// What the popover shows besides the snapshot. It resets when the popover closes.
@MainActor
final class PopoverUIState: ObservableObject {
    enum Page {
        case main
        /// The custom profile form, which replaces everything below the header.
        case form(ProfileDraft)
    }

    @Published var page: Page
    /// "Calibrate…" was chosen: the calibration row shows even at a zero offset.
    @Published var isCalibrating: Bool

    init(page: Page = .main, isCalibrating: Bool = false) {
        self.page = page
        self.isCalibrating = isCalibrating
    }

    var isFormOpen: Bool {
        if case .form = page { true } else { false }
    }

    /// The popover closed. An open form stays, with what was typed, because looking up a spec elsewhere closes the
    /// popover; it closes when the output changes instead.
    func popoverDidClose() {
        isCalibrating = false
    }
}

/// The popover. It renders a `DisplaySnapshot` and calls back through `LimiterActions`, so it can be rendered from
/// fixtures without the audio engine.
struct PopoverView: View {
    let snapshot: DisplaySnapshot
    let actions: LimiterActions
    @ObservedObject var ui: PopoverUIState

    /// The layouts the popover switches between; the window resizes only when this changes.
    private enum Layout: Equatable {
        case headerOnly, tiles, main, form
    }

    private var layout: Layout {
        if ui.isFormOpen { return .form }
        return switch snapshot.mode {
        case .noDevice, .builtInSpeakers, .notLimited: .headerOnly
        case .unknown: .tiles
        case .limiting: .main
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Design.sectionSpacing) {
            HeaderBar(
                mode: snapshot.mode, deviceName: snapshot.deviceName, enabled: snapshot.enabled,
                customProfiles: snapshot.customProfiles, recentProfiles: snapshot.recentProfiles,
                opensAtLogin: snapshot.opensAtLogin,
                isFormOpen: ui.isFormOpen, actions: actions, ui: ui
            )
            .equatable()

            content
        }
        .padding(Design.outerPadding)
        .frame(width: Design.popoverWidth, alignment: .topLeading)
        .motion(.mode, value: layout)
        .onChange(of: snapshot.deviceUID) {
            // The form belongs to the output it was opened for: saving a new profile assigns it to the current one.
            if ui.isFormOpen { ui.page = .main }
        }
    }

    @ViewBuilder private var content: some View {
        switch (ui.page, snapshot.mode) {
        case (.form(let draft), _):
            ProfileForm(draft: draft, jack: snapshot.jack, actions: actions, ui: ui)
                .motionTransition(.mode)
        case (.main, .limiting(let profile)):
            MainLayout(snapshot: snapshot, profile: profile, actions: actions, isCalibrating: ui.isCalibrating)
                .motionTransition(.mode)
        case (.main, .unknown(let suggestion)):
            ChoiceTiles(suggestion: suggestion, customProfiles: snapshot.customProfiles, actions: actions) {
                ui.page = .form(ProfileDraft())
            }
            .motionTransition(.mode)
        case (.main, .noDevice), (.main, .builtInSpeakers), (.main, .notLimited):
            EmptyView()
        }
    }
}

/// Level, volume, limit and the conditional rows, for an output with a profile (states 1–8 and 13).
private struct MainLayout: View {
    let snapshot: DisplaySnapshot
    let profile: HeadphoneProfile
    let actions: LimiterActions
    let isCalibrating: Bool
    @FocusState private var sliderFocused: Bool

    private var showsCalibration: Bool {
        profile.needsCalibration && (snapshot.offset != 0 || isCalibrating)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Design.sectionSpacing) {
            LevelPlatter(
                reading: snapshot.reading, limit: snapshot.limit, enabled: snapshot.enabled,
                needsAttention: snapshot.needsAttention)
                .background(LimitScrollMonitor(limit: snapshot.limit, actions: actions))

            Grid(horizontalSpacing: Design.rowSpacing, verticalSpacing: Design.sectionSpacing) {
                if !snapshot.noVolumeControl {
                    VolumeGauge(
                        volume: snapshot.volume ?? 0, ceiling: snapshot.ceiling, engaged: snapshot.ceilingEngaged,
                        pushCount: snapshot.ceilingPushCount, muted: snapshot.reading == .muted)
                    .motionTransition(.row)
                }

                LimitRow(limit: snapshot.limit, enabled: snapshot.enabled, actions: actions, sliderFocus: $sliderFocused)
            }

            if showsCalibration {
                CalibrationRow(offset: snapshot.offset, enabled: snapshot.enabled, actions: actions)
                    .motionTransition(.row)
            }
        }
        .background(LimitKeyMonitor(limit: snapshot.limit, sliderFocused: sliderFocused, actions: actions))
        .motion(.row, value: snapshot.noVolumeControl)
        .motion(.row, value: showsCalibration)
    }
}
