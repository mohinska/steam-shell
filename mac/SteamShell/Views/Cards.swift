import SwiftUI

/// The first of several addresses that has a picture; until then a drawn scene.
struct Cover: View {
    let urls: [URL]
    let seed: Int
    @State private var image: CGImage?

    var body: some View {
        ZStack {
            if let image {
                Image(decorative: image, scale: 2).resizable().aspectRatio(contentMode: .fill)
            } else {
                SpritePicture(seed: seed).aspectRatio(1, contentMode: .fit).frame(maxWidth: 96).opacity(0.5)
            }
        }
        .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity)
        .background(Look.card)
        .task(id: urls) { image = await Pictures.shared.first(of: urls) }
        .accessibilityHidden(true)
    }
}

/// Picture, name and one line below. The chosen card has a ring in the accent colour.
struct Card<Note: View>: View {
    let title: String
    let urls: [URL]
    let seed: Int
    /// width to height of the picture
    let shape: CGFloat
    let chosen: Bool
    let action: () -> Void
    @ViewBuilder let note: () -> Note
    @State private var hovered = false
    @Environment(\.accessibilityReduceMotion) private var calm

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 8) {
                Color.clear
                    .aspectRatio(shape, contentMode: .fit)
                    .overlay { Cover(urls: urls, seed: seed) }
                    .clipShape(.rect(cornerRadius: Look.corner))
                    .overlay { RoundedRectangle(cornerRadius: Look.corner).strokeBorder(.separator) }
                    .padding(4)
                    .overlay { if chosen { RoundedRectangle(cornerRadius: Look.corner + 4).strokeBorder(Color.accentColor, lineWidth: 3) } }
                    .scaleEffect(hovered && !calm ? 1.015 : 1)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).font(.system(size: 14, weight: .semibold)).lineLimit(1)
                    note().font(.system(size: 12)).foregroundStyle(.secondary).lineLimit(1)
                }
                .padding(.horizontal, 6)
            }
        }
        .buttonStyle(PressStyle())
        .onHover { hovered = $0 }
        .animation(calm ? nil : .bounce, value: hovered)
        .animation(calm ? nil : .easeOut(duration: 0.12), value: chosen)
        .accessibilityAddTraits(chosen ? .isSelected : [])
    }
}

/// Equal columns as many as fit; tells the model how many, so that the arrows know where up and down lead.
struct Cards<Content: View>: View {
    let model: AppModel
    let group: CardGroup
    let card: CGFloat
    var gap: CGFloat = 18
    @ViewBuilder let content: () -> Content

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: gap, alignment: .top), count: model.columns[group] ?? 3), spacing: gap) {
            content()
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width in
            model.columns[group] = CardGrid.columns(width: width, card: card, gap: gap)
        }
    }
}

/// A game of this Mac: its icon has a shape of its own, so there is no frame around it.
struct MacCard: View {
    let game: MacGame
    let chosen: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 2) {
                AppIcon(path: game.path) // macOS leaves an empty edge around every icon, so no more is added
                    .background(chosen ? AnyShapeStyle(.quaternary) : AnyShapeStyle(.clear), in: .rect(cornerRadius: Look.corner + 4))
                    .overlay { if chosen { RoundedRectangle(cornerRadius: Look.corner + 4).strokeBorder(Color.accentColor, lineWidth: 3) } }
                Text(game.name).font(.system(size: 13, weight: .semibold)).lineLimit(1)
            }
        }
        .buttonStyle(PressStyle())
        .springy(chosen)
        .accessibilityAddTraits(chosen ? .isSelected : [])
    }
}
