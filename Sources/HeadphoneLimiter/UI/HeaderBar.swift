import SwiftUI

/// Status circle, device name, profile pop-up, Options menu and the limiting switch (docs/DESIGN.md §4.1).
/// Equatable, so the 10 Hz level updates do not rebuild the menus.
struct HeaderBar: View, Equatable {
    let mode: DisplaySnapshot.Mode
    let deviceName: String?
    let enabled: Bool
    let customProfiles: [HeadphoneProfile]
    let recentProfiles: [HeadphoneProfile]
    let showMenuBarLevel: Bool
    let opensAtLogin: Bool
    let isFormOpen: Bool
    let actions: LimiterActions
    let ui: PopoverUIState

    nonisolated static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.mode == rhs.mode && lhs.deviceName == rhs.deviceName && lhs.enabled == rhs.enabled
            && lhs.customProfiles == rhs.customProfiles && lhs.recentProfiles == rhs.recentProfiles
            && lhs.showMenuBarLevel == rhs.showMenuBarLevel && lhs.opensAtLogin == rhs.opensAtLogin
            && lhs.isFormOpen == rhs.isFormOpen
    }

    private var symbol: String {
        switch mode {
        case .noDevice: "speaker.slash.fill"
        case .unknown: "headphones"
        case .notLimited: "speaker.wave.2.fill"
        case .limiting(let profile): profile.symbol
        }
    }

    private var name: String {
        if mode == .noDevice { return "No Output" }
        return deviceName ?? "No Output"
    }

    private var showsProfileMenu: Bool {
        switch mode {
        case .limiting, .notLimited: true
        case .noDevice, .unknown: false
        }
    }

    /// Limiting is on and a profile applies. Without a profile the switch shows off, whatever the setting.
    private var limiting: Bool { enabled && mode.profile != nil }

    var body: some View {
        HStack(spacing: Design.headerSpacing) {
            StatusCircle(symbol: symbol, active: limiting)

            VStack(alignment: .leading, spacing: Design.nameStackSpacing) {
                Text(name)
                    .font(.headline)
                    .lineLimit(1)
                    .truncationMode(.tail)

                if showsProfileMenu {
                    ProfileMenu(
                        current: mode.profile, notLimited: mode == .notLimited, recentProfiles: recentProfiles,
                        customProfiles: customProfiles, actions: actions, ui: ui)
                        .disabled(isFormOpen)
                }
            }
            // Fills the row instead of a spacer, so a long name gets every point up to the Options button.
            .frame(maxWidth: .infinity, alignment: .leading)

            OptionsMenu(showMenuBarLevel: showMenuBarLevel, opensAtLogin: opensAtLogin, actions: actions)

            Toggle("Limit Loudness", isOn: Binding(get: { limiting }, set: actions.setEnabled))
                .toggleStyle(.switch)
                .controlSize(.small)
                .labelsHidden()
                .disabled(mode.profile == nil)
                .tooltip("Limit Loudness")
        }
        .frame(height: Design.headerHeight)
    }
}

/// The profile's symbol on the accent colour while it is being limited, on a neutral fill otherwise. An indicator,
/// not a control: the pop-up beside it conveys the profile.
private struct StatusCircle: View {
    let symbol: String
    let active: Bool

    var body: some View {
        Image(systemName: symbol)
            .font(Design.statusCircleGlyph)
            .foregroundStyle(active ? AnyShapeStyle(.white) : AnyShapeStyle(.secondary))
            .symbolReplaceTransition()
            .frame(width: Design.statusCircle, height: Design.statusCircle)
            .background(Circle().fill(active ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(.fill.tertiary)))
            .motion(.statusCircle, value: active)
            .motion(.statusCircle, value: symbol)
            .accessibilityHidden(true)
    }
}

/// The pop-up that chooses what the current output is (§8).
private struct ProfileMenu: View {
    let current: HeadphoneProfile?
    let notLimited: Bool
    let recentProfiles: [HeadphoneProfile]
    let customProfiles: [HeadphoneProfile]
    let actions: LimiterActions
    let ui: PopoverUIState
    @Environment(\.isEnabled) private var isEnabled
    @StateObject private var hover = HoverState()

    var body: some View {
        Menu {
            if let current { ProfileItem(profile: current, current: current, assign: actions.assign) }
            ForEach(recentProfiles) { ProfileItem(profile: $0, current: current, assign: actions.assign) }
            if current != nil || !recentProfiles.isEmpty { Divider() }

            CatalogueItems(current: current, customProfiles: customProfiles, assign: actions.assign)

            Divider()
            Button("New Headphones…") { ui.page = .form(ProfileDraft()) }
            if let current, current.isCustom {
                Button("Edit “\(current.name)”…") { ui.page = .form(ProfileDraft(editing: current)) }
            }
            if let current, !current.isCustom, current.spec.connection != .wireless {
                Button("Duplicate “\(current.name)”…") { ui.page = .form(ProfileDraft(duplicating: current)) }
            }
            if let current, current.needsCalibration {
                Button("Calibrate…") { ui.isCalibrating = true }
            }

            Divider()
            Toggle(isOn: Binding(get: { notLimited }, set: { _ in actions.assign(nil) })) {
                Label("Not Headphones", systemImage: "speaker.wave.2")
            }
        } label: {
            PopUpLabel(title: current?.name ?? "Not Headphones")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        // The plain style keeps the label as drawn; the borderless one would move the chevron in front of the name.
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .fixedSize(horizontal: false, vertical: true)
        .padding(Design.hoverPadding)
        .background(Capsule().fill(.fill.quaternary).opacity(isEnabled && hover.isHovering ? 1 : 0))
        .padding(.leading, -Design.hoverPadding.leading)
        .onHover { hover.isHovering = $0 }
    }
}

/// A pop-up's value with the up-down chevron, as the system's borderless pop-up buttons show it.
private struct PopUpLabel: View {
    let title: String

    var body: some View {
        HStack(spacing: Design.labelChevronSpacing) {
            Text(title)
                .lineLimit(1)
                .truncationMode(.middle)
            Image(systemName: "chevron.up.chevron.down")
                .font(Design.popUpChevron)
                .accessibilityHidden(true)
        }
    }
}

@MainActor
private final class HoverState: ObservableObject {
    @Published var isHovering = false
}

/// The catalogue part of the dropdown: AirPods, Beats, Over-Ear & On-Ear, In-Ear, Generic Headphones, then the
/// user's own profiles.
struct CatalogueItems: View {
    let current: HeadphoneProfile?
    let customProfiles: [HeadphoneProfile]
    let assign: (HeadphoneProfile?) -> Void

    var body: some View {
        ForEach(Catalogue.groups) { group in
            Menu(group.title) {
                switch group.content {
                case .models(let models):
                    ForEach(models) { ProfileItem(profile: $0, current: current, assign: assign) }
                case .brands(let brands):
                    ForEach(brands, id: \.name) { brand in
                        Menu(brand.name) {
                            ForEach(brand.models) { ProfileItem(profile: $0, current: current, assign: assign) }
                        }
                    }
                }
            }
        }
        ForEach(Catalogue.generic) { ProfileItem(profile: $0, current: current, assign: assign) }

        if !customProfiles.isEmpty {
            Divider()
            Section("My Headphones") {
                ForEach(customProfiles) { ProfileItem(profile: $0, current: current, assign: assign) }
            }
        }
    }
}

/// A profile in a menu; the current one gets the native checkmark.
private struct ProfileItem: View {
    let profile: HeadphoneProfile
    let current: HeadphoneProfile?
    let assign: (HeadphoneProfile?) -> Void

    var body: some View {
        Toggle(isOn: Binding(get: { current?.id == profile.id }, set: { _ in assign(profile) })) {
            Label(profile.name, systemImage: profile.symbol)
        }
    }
}

/// The preset catalogue arranged for the menus once: AirPods and Beats newest first, the other categories in brand
/// submenus sorted by name.
private enum Catalogue {
    struct Brand {
        let name: String
        let models: [HeadphoneProfile]
    }

    struct Submenu: Identifiable {
        enum Content {
            case models([HeadphoneProfile])
            case brands([Brand])
        }

        let title: String
        let content: Content
        var id: String { title }
    }

    static let groups: [Submenu] = [
        Submenu(title: "AirPods", content: .models(newestFirst(.airpods))),
        Submenu(title: "Beats", content: .models(newestFirst(.beats))),
        Submenu(title: "Over-Ear & On-Ear", content: .brands(byBrand(.overEar))),
        Submenu(title: "In-Ear", content: .brands(byBrand(.inEar))),
    ]

    static let generic = HeadphoneProfile.catalog.filter { $0.category == .generic }

    private static func newestFirst(_ category: ProfileCategory) -> [HeadphoneProfile] {
        HeadphoneProfile.catalog.filter { $0.category == category }.sorted { $0.releaseOrder > $1.releaseOrder }
    }

    private static func byBrand(_ category: ProfileCategory) -> [Brand] {
        let profiles = HeadphoneProfile.catalog.filter { $0.category == category }
        return Dictionary(grouping: profiles) { $0.brand ?? "" }
            .map { name, models in
                // Standard comparison orders the numbers in names: "DT 770 PRO 32 Ω" before "250 Ω".
                Brand(name: name, models: models.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending })
            }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }
}

/// The `ellipsis` menu: menu bar level, Open at Login, About and Quit (§9).
private struct OptionsMenu: View {
    let showMenuBarLevel: Bool
    let opensAtLogin: Bool
    let actions: LimiterActions

    var body: some View {
        GlassEffectContainer(spacing: Design.glassSpacing) {
            Menu {
                Toggle("Show Level in Menu Bar", isOn: Binding(get: { showMenuBarLevel }, set: actions.setShowMenuBarLevel))
                Toggle("Open at Login", isOn: Binding(get: { opensAtLogin }, set: actions.setOpensAtLogin))

                Divider()
                Button("About Headphone Limiter") {
                    NSApp.activate()
                    NSApp.orderFrontStandardAboutPanel(nil)
                }
                Button("Quit Headphone Limiter") { NSApp.terminate(nil) }
                    .keyboardShortcut("q")
            } label: {
                Image(systemName: "ellipsis")
            }
            .menuStyle(.button)
            .buttonStyle(.glass)
            .buttonBorderShape(.circle)
            .controlSize(.small)
            .menuIndicator(.hidden)
            .accessibilityLabel("Options")
            .tooltip("Options")
        }
        .fixedSize()
    }
}

extension View {
    /// A tooltip for a control whose accessibility label says the same. `.help` also sets the accessibility hint, which
    /// VoiceOver would speak after the label as a repeat of it, so the hint is cleared.
    func tooltip(_ text: String) -> some View {
        help(text).accessibilityHint(Text(verbatim: ""))
    }
}
