import SwiftUI

/// Draws a picture out of dots: ink on paper in the light theme, light on black in the dark one.
/// `shown` from 0 to 1 lets it appear dot by dot, from the left.
private struct DotCanvas: View {
    let image: DotImage?
    var shown = 1.0
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Canvas { context, size in
            guard let image, image.cols > 0, image.rows > 0 else { return }
            let cell = max(size.width / CGFloat(image.cols), size.height / CGFloat(image.rows))
            let left = (size.width - cell * CGFloat(image.cols)) / 2
            // a photo is cut at both edges, a scene only above, it stands on its ground
            let spare = size.height - cell * CGFloat(image.rows)
            let top = image.photo ? spare / 2 : spare
            // from faint to strong in small steps, so that a dot can brighten smoothly; the last one is for lights
            let steps = 12
            var layers = [Path](repeating: Path(), count: steps + 1)
            for y in 0..<image.rows {
                for x in 0..<image.cols {
                    let value = image.values[y * image.cols + x]
                    var ink = image.photo && scheme == .light ? 1 - value : min(value, 1)
                    if shown < 1 {
                        let wait = Double(x) / Double(image.cols) * 0.6 + Double((x * 7 + y * 13) % 10) * 0.012
                        ink *= min(max((shown - wait) / 0.28, 0), 1)
                    }
                    let side = cell * (0.28 + 0.56 * ink)
                    let inset = (cell - side) / 2
                    let dot = CGRect(x: left + CGFloat(x) * cell + inset, y: top + CGFloat(y) * cell + inset, width: side, height: side)
                    layers[value > 1 ? steps : min(Int(ink * Double(steps)), steps - 1)].addRect(dot)
                }
            }
            for step in 0..<steps {
                // the background of a scene is made of faint dots, it needs more light than a photo
                let strength = pow(Double(step) / Double(steps - 1), image.photo ? 1 : 0.65)
                context.fill(layers[step], with: .color(.primary.opacity(0.14 + 0.82 * strength)))
            }
            context.fill(layers[steps], with: .color(.orange))
        }
        .background(scheme == .dark ? Color.black : Color(white: 0.945))
        .clipShape(.rect(cornerRadius: Look.corner))
        .accessibilityHidden(true)
    }
}

/// The wide picture of a game. A new one appears dot by dot.
struct DotPicture: View {
    private static let time = 0.55
    let image: DotImage?
    @State private var since = Date.distantPast
    @State private var moving = false
    @Environment(\.accessibilityReduceMotion) private var calm

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 40, paused: !moving)) { now in
            DotCanvas(image: image, shown: moving ? min(now.date.timeIntervalSince(since) / Self.time, 1) : 1)
        }
        .onChange(of: image, initial: true) { // before the new picture is drawn, so that it does not flash
            since = .now
            moving = !calm && image != nil
        }
        .task(id: image) {
            try? await Task.sleep(for: .seconds(Self.time))
            if !Task.isCancelled { moving = false }
        }
    }
}

/// The wide picture on the page of a game: dots, and the real one while the pointer is over it.
struct HeroPicture: View {
    let model: AppModel
    let id: Int
    /// the picture from the page of the store, for games that have no other
    var other: URL?
    @State private var original: CGImage?
    @State private var held = false
    @Environment(\.accessibilityReduceMotion) private var calm

    var body: some View {
        DotPicture(image: model.art)
            .overlay {
                if let original {
                    Image(decorative: original, scale: 1).resizable().interpolation(.high).aspectRatio(contentMode: .fill)
                        .opacity(held ? 1 : 0)
                        .allowsHitTesting(false)
                }
            }
            .frame(height: 264)
            .clipShape(.rect(cornerRadius: Look.corner))
            .contentShape(.rect)
            .onHover { held = $0 }
            .animation(calm ? nil : .easeInOut(duration: 0.3), value: held)
            .task(id: [String(id), other?.absoluteString ?? ""]) {
                original = nil
                guard !model.sample else { return }
                try? await Task.sleep(for: .milliseconds(200)) // not for every game passed on the way
                if Task.isCancelled { return }
                let image = await Art.shared.original(id, other: other)
                if !Task.isCancelled { original = image }
            }
    }
}

/// A small moving scene for a moment of waiting. With "reduce motion" it is a still picture.
struct ScenePlayer: View {
    let scene: DotScene
    @State private var start = Date.now
    @Environment(\.accessibilityReduceMotion) private var calm

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60, paused: calm)) { now in
            DotCanvas(image: scene.frame(at: now.date.timeIntervalSince(start) + 2))
        }
    }
}

/// Nine dots, a light runs around them. Instead of a system spinner.
struct DotSpinner: View {
    private static let way = [(0, 0), (1, 0), (2, 0), (2, 1), (2, 2), (1, 2), (0, 2), (0, 1)]
    var side: CGFloat = 16
    @Environment(\.accessibilityReduceMotion) private var calm

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60, paused: calm)) { now in
            let head = now.date.timeIntervalSinceReferenceDate * 9
            Canvas { context, size in
                let dot = size.width / 3
                for (index, place) in Self.way.enumerated() {
                    let behind = (head - Double(index)).truncatingRemainder(dividingBy: 8)
                    let rect = CGRect(x: CGFloat(place.0) * dot, y: CGFloat(place.1) * dot, width: dot * 0.78, height: dot * 0.78)
                    context.fill(Path(rect), with: .color(.primary.opacity(max(1 - behind / 6, 0.15))))
                }
            }
        }
        .frame(width: side, height: side)
        .accessibilityLabel("Loading")
    }
}

/// The strip of achievements before they are known: a wave goes through the lines.
struct StripLoader: View {
    @Environment(\.accessibilityReduceMotion) private var calm

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: calm)) { now in
            let time = now.date.timeIntervalSinceReferenceDate
            Canvas { context, size in
                for index in 0..<Int(size.width / 8) {
                    let wave = pow(max(sin(Double(index) * 0.16 - time * 5), 0), 3)
                    let height = size.height * (0.45 + 0.55 * wave)
                    let line = CGRect(x: CGFloat(index) * 8, y: (size.height - height) / 2, width: 3, height: height)
                    context.fill(Path(line), with: .color(.primary.opacity(0.15 + 0.6 * wave)))
                }
            }
        }
        .frame(height: 32)
        .accessibilityLabel("Loading achievements")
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

/// The sign of a system; its name shows under the pointer. SF Symbols has no sign for Linux, a terminal stands for it.
struct SystemIcon: View {
    private static let symbols = ["macOS": "apple.logo", "Windows": "square.grid.2x2.fill", "Linux": "terminal.fill"]
    let name: String

    var body: some View {
        Image(systemName: Self.symbols[name] ?? "questionmark")
            .font(.system(size: 14, weight: .medium))
            .frame(width: 18, height: 18)
            .help(name)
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
