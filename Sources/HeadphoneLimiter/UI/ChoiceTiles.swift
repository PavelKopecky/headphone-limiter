import SwiftUI

/// The two choices for a headphone-like output that nothing matched (docs/DESIGN.md §6): the suggested profile (or
/// the catalogue) and Not Headphones.
struct ChoiceTiles: View {
    let suggestion: HeadphoneProfile?
    let customProfiles: [HeadphoneProfile]
    let actions: LimiterActions
    let newHeadphones: () -> Void

    var body: some View {
        GlassEffectContainer(spacing: Design.glassSpacing) {
            HStack(spacing: Design.tileSpacing) {
                profileTile

                Button { actions.assign(nil) } label: {
                    TileLabel(symbol: "speaker.wave.2", title: "Not Headphones")
                }
                .buttonStyle(.glass)
                .glassTransition()
            }
            .buttonBorderShape(.roundedRectangle(radius: Design.platterRadius))
            // A menu's label otherwise keeps its ideal width instead of its half of the row.
            .buttonSizing(.flexible)
            // Both tiles take the taller one's height.
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// The chevron of a tile that opens the catalogue sits in its top-trailing corner, outside the button style's
    /// padding, so it keeps its place however the title wraps and whichever control draws the tile.
    @ViewBuilder private var profileTile: some View {
        if let suggestion {
            // A Menu with a primary action draws as a split button and flattens the tile's label, so the tile is a
            // button and only its chevron opens the catalogue.
            Button { actions.assign(suggestion) } label: {
                TileLabel(symbol: suggestion.symbol, title: suggestion.name)
            }
            .buttonStyle(.glassProminent)
            .overlay(alignment: .topTrailing) {
                Menu {
                    catalogue
                } label: {
                    TileChevron()
                        // The prominent button's label colour.
                        .foregroundStyle(.white)
                        .padding(Design.chevronHitInset)
                        .contentShape(Rectangle())
                }
                .menuStyle(.button)
                .buttonStyle(.plain)
                .menuIndicator(.hidden)
                .fixedSize()
                .padding(Design.tileChevronInset - Design.chevronHitInset)
                .accessibilityLabel("Headphones")
            }
            .glassTransition()
        } else {
            Menu {
                catalogue
            } label: {
                TileLabel(symbol: "headphones", title: "Headphones")
            }
            .menuStyle(.button)
            .buttonStyle(.glass)
            .menuIndicator(.hidden)
            .overlay(alignment: .topTrailing) {
                TileChevron()
                    .padding(Design.tileChevronInset)
                    .allowsHitTesting(false)
            }
            .glassTransition()
        }
    }

    @ViewBuilder private var catalogue: some View {
        CatalogueItems(current: nil, customProfiles: customProfiles, assign: actions.assign)
        Divider()
        Button("New Headphones…", action: newHeadphones)
    }
}

/// The tile's symbol over its title, centred on one axis. Titles wrap to two lines; the symbol keeps a fixed distance
/// from the top, so the two tiles' symbols stay level whichever title wraps, and the title keeps the same distance
/// from the bottom.
private struct TileLabel: View {
    let symbol: String
    let title: String

    var body: some View {
        VStack(spacing: Design.tileContentSpacing) {
            Image(systemName: symbol)
                .font(Design.tileGlyph)
                .frame(height: Design.tileSymbolHeight)
                .accessibilityHidden(true)

            Text(title)
                .font(Design.tileLabel)
                .lineLimit(2)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, Design.tileVerticalInset)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}

/// Marks a tile that opens the catalogue.
private struct TileChevron: View {
    var body: some View {
        Image(systemName: "chevron.down")
            .font(Design.tileChevron)
            .accessibilityHidden(true)
    }
}
