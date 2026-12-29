import SwiftUI

/// Draws a picture out of dots: ink on paper in the light theme, light on black in the dark one.
struct DotPicture: View {
    let image: DotImage?
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Canvas { context, size in
            guard let image, image.cols > 0, image.rows > 0 else { return }
            let cell = max(size.width / CGFloat(image.cols), size.height / CGFloat(image.rows))
            let left = (size.width - cell * CGFloat(image.cols)) / 2
            // a photo is cut at both edges, a scene only above, it stands on its ground
            let spare = size.height - cell * CGFloat(image.rows)
            let top = image.photo ? spare / 2 : spare
            var layers = [Path(), Path(), Path()]
            for y in 0..<image.rows {
                for x in 0..<image.cols {
                    let value = image.values[y * image.cols + x]
                    let ink = image.photo && scheme == .light ? 1 - value : value
                    let side = cell * (0.28 + 0.56 * ink)
                    let inset = (cell - side) / 2
                    let dot = CGRect(x: left + CGFloat(x) * cell + inset, y: top + CGFloat(y) * cell + inset, width: side, height: side)
                    layers[ink < 0.2 ? 0 : ink < 0.65 ? 1 : 2].addRect(dot)
                }
            }
            for (layer, strength) in zip(layers, [0.16, 0.5, 0.94]) {
                context.fill(layer, with: .color(.primary.opacity(strength)))
            }
        }
        .background(scheme == .dark ? Color.black : Color(white: 0.945))
        .clipShape(.rect(cornerRadius: Look.corner))
        .accessibilityHidden(true)
    }
}

/// A number on a dot-matrix display; what follows ":" or "/" is paler.
struct DotNumber: View {
    let text: String
    var dot: CGFloat = 5
    var label = ""

    var body: some View {
        let (dots, width) = DotFont.dots(text)
        let split = text.firstIndex { $0 == ":" || $0 == "/" }.map { text.distance(from: text.startIndex, to: $0) } ?? text.count
        Canvas { context, _ in
            for item in dots {
                let rect = CGRect(x: CGFloat(item.x) * dot, y: CGFloat(item.y) * dot, width: dot * 0.86, height: dot * 0.86)
                context.fill(Path(rect), with: .color(.primary.opacity(item.sign < split ? 1 : 0.5)))
            }
        }
        .frame(width: CGFloat(width) * dot, height: 7 * dot)
        .accessibilityElement()
        .accessibilityLabel(label.isEmpty ? text : label + " " + text)
    }
}

/// One line for every achievement: dark ones are unlocked, the red one was the last. The lines are equally far apart
/// for all games, so a longer strip means more achievements; what does not fit goes on in the next row.
struct AchievementStrip: View {
    private static let step: CGFloat = 8, thick: CGFloat = 3, tall: CGFloat = 32, gap: CGFloat = 8
    let set: AchievementSet
    @State private var width: CGFloat = 400

    var body: some View {
        let total = set.total, done = set.doneCount
        let (perRow, rows) = CardGrid.rows(count: total, width: width, step: Self.step)
        Canvas { context, _ in
            for index in 0..<total {
                let line = CGRect(x: CGFloat(index % perRow) * Self.step, y: CGFloat(index / perRow) * (Self.tall + Self.gap),
                                  width: Self.thick, height: Self.tall)
                let color: Color = index == done - 1 ? Look.last : .primary.opacity(index < done ? 0.9 : 0.2)
                context.fill(Path(line), with: .color(color))
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: CGFloat(rows) * (Self.tall + Self.gap) - Self.gap)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .accessibilityElement()
        .accessibilityLabel("\(done) of \(total) achievements unlocked")
    }
}

struct SpritePicture: View {
    let seed: Int

    var body: some View {
        Canvas { context, size in
            let rows = Sprite.all[abs(seed) % Sprite.all.count]
            let dot = size.width / 16
            for (y, row) in rows.enumerated() {
                for (x, sign) in row.enumerated() where sign == "#" {
                    context.fill(Path(CGRect(x: CGFloat(x + 2) * dot, y: CGFloat(y + 2) * dot, width: dot * 0.86, height: dot * 0.86)),
                                 with: .color(.primary.opacity(0.9)))
                }
            }
        }
        .accessibilityHidden(true)
    }
}

/// The sign of a system; its name shows under the pointer.
struct SystemIcon: View {
    let name: String
    var side: CGFloat = 16

    var body: some View {
        Canvas { context, size in
            let dot = size.width / 12
            var path = Path()
            for (y, row) in (Sprite.systems[name] ?? []).enumerated() {
                for (x, sign) in row.enumerated() where sign == "#" {
                    path.addRect(CGRect(x: CGFloat(x) * dot, y: CGFloat(y) * dot, width: dot, height: dot))
                }
            }
            context.fill(path, with: .foreground)
        }
        .frame(width: side, height: side)
        .help(name)
        .accessibilityElement()
        .accessibilityLabel(name)
    }
}

/// The systems a game runs on.
struct SystemIcons: View {
    let platforms: Platforms

    var body: some View {
        HStack(spacing: 9) {
            ForEach(platforms.all.filter(\.there), id: \.name) { SystemIcon(name: $0.name) }
        }
    }
}

/// A small picture from Steam, or a drawing while there is none.
struct Thumb: View {
    let url: URL?
    let seed: Int
    var side: CGFloat = 32
    var round = false

    var body: some View {
        AsyncImage(url: url) { phase in
            if let image = phase.image {
                image.resizable().aspectRatio(contentMode: .fill)
            } else {
                SpritePicture(seed: seed).background(Look.card)
            }
        }
        .frame(width: side, height: side)
        .clipShape(.rect(cornerRadius: round ? side / 2 : side * 0.22))
        .accessibilityHidden(true)
    }
}
