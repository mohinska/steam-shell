import SwiftUI

/// Colours, sizes and buttons that all screens share. The colours are those of macOS, so both themes and the
/// accent of the system come for free; red marks only the last achievement.
enum Look {
    static let card = Color(nsColor: .quaternarySystemFill)
    static let last = Color(nsColor: .systemRed)
    static let corner: CGFloat = 12
    static let small: CGFloat = 8
    /// between cards, and between the parts of one card
    static let gap: CGFloat = 14
    /// from the edge of the window to everything on a page
    static let edge: CGFloat = 24
    /// a grid of cards starts a little further out: every picture has room for its ring
    static let ring: CGFloat = 4
    /// the two columns of the page of a game
    static let main: CGFloat = 640, side: CGFloat = 250
    /// of buttons and menus that stand in a column
    static let wide: CGFloat = 160
}

/// All sizes of titles. The others are 13 (the system's own) for text and 12 for what is said in passing.
extension Font {
    /// the name of a game or a studio on its page
    static let pageTitle = Font.system(size: 32, weight: .bold)
    /// the name of what a window or a screen is about
    static let heading = Font.system(size: 24, weight: .bold)
    /// of a group of cards
    static let groupTitle = Font.system(size: 18, weight: .bold)
    /// inside a card
    static let cardTitle = Font.system(size: 16, weight: .bold)
    /// descriptions
    static let reading = Font.system(size: 15)
    static let button = Font.system(size: 13, weight: .semibold)
    static let small = Font.system(size: 12)
}

extension Animation {
    static let bounce = Animation.spring(duration: 0.32, bounce: 0.25)
    /// for the keys, which have to be there as soon as ⌘ is held
    static let quick = Animation.easeOut(duration: 0.1)
}

extension View {
    func card(padding: CGFloat = 20) -> some View {
        self.padding(padding)
            .frame(maxWidth: .infinity, alignment: .topLeading)
            .background(Look.card, in: .rect(cornerRadius: Look.corner))
    }
}

extension View {
    /// The edges of a page that scrolls.
    func page() -> some View { padding(.horizontal, Look.edge).padding(.bottom, Look.edge) }

    /// Everything that floats above the page: the search, an achievement up close, the news of an update.
    func floating() -> some View {
        background(.regularMaterial, in: .rect(cornerRadius: Look.corner))
            .overlay { RoundedRectangle(cornerRadius: Look.corner).strokeBorder(.separator) }
            .shadow(color: .black.opacity(0.3), radius: 30, y: 16)
    }

    /// The plate of every small button, link and menu.
    func plate(on: Bool = false, width: CGFloat? = nil) -> some View {
        font(.button)
            .foregroundStyle(on ? AnyShapeStyle(.white) : AnyShapeStyle(.primary))
            .padding(.horizontal, 12)
            .frame(width: width, height: 30)
            .background(on ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(.quaternary), in: .rect(cornerRadius: Look.small))
    }
}

/// Dims the page under something that floats. It lies apart from it, so it covers the whole window at once and only fades.
struct Dim: View {
    var strength = 0.3
    let close: () -> Void
    @Environment(\.accessibilityReduceMotion) private var calm

    var body: some View {
        Color.black.opacity(strength).ignoresSafeArea()
            .onTapGesture(perform: close)
            .accessibilityHidden(true)
            .transition(.opacity.animation(calm ? nil : .easeOut(duration: 0.15)))
    }
}

private struct Springy<Value: Equatable>: ViewModifier {
    let value: Value
    @Environment(\.accessibilityReduceMotion) private var calm
    func body(content: Content) -> some View { content.animation(calm ? nil : .bounce, value: value) }
}

/// A short press that answers a key, as if the button was clicked.
private struct Tap: ViewModifier {
    let count: Int
    @Environment(\.accessibilityReduceMotion) private var calm

    func body(content: Content) -> some View {
        content.phaseAnimator([1.0, 0.93], trigger: count) { view, scale in
            view.scaleEffect(calm ? 1 : scale)
        } animation: { _ in .spring(duration: 0.18, bounce: 0.4) }
    }
}

extension View {
    /// What depends on the value moves with the spring of the app; nothing moves with "reduce motion".
    func springy<Value: Equatable>(_ value: Value) -> some View { modifier(Springy(value: value)) }
    func tapped(_ count: Int) -> some View { modifier(Tap(count: count)) }
}

/// Gives way when pressed.
struct PressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var calm

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .contentShape(.rect)
            .scaleEffect(configuration.isPressed && !calm ? 0.95 : 1)
            .opacity(configuration.isPressed ? 0.8 : 1)
            .animation(.bounce, value: configuration.isPressed)
    }
}

/// Keys drawn like those of a keyboard, one cap for each.
struct KeyCaps: View {
    let text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 5)
        HStack(spacing: 3) {
            ForEach(Array(KeyNames.split(text).enumerated()), id: \.offset) { _, key in
                Text(key)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Color.primary)
                    .padding(.horizontal, 5)
                    .frame(minWidth: 19)
                    .frame(height: 18)
                    .background {
                        shape.fill(Color.primary.opacity(0.3)).offset(y: 1.5) // the side of the key
                        shape.fill(Color(nsColor: .windowBackgroundColor))
                        shape.fill(Color(nsColor: .controlColor))
                        shape.strokeBorder(.separator)
                    }
            }
        }
        .fixedSize()
    }
}

/// The keys of an action, seen only while ⌘ is held. Their place stays empty until then.
struct Keys: View {
    let text: String
    @Environment(\.accessibilityReduceMotion) private var calm
    init(_ text: String) { self.text = text }

    var body: some View {
        let shown = KeyHints.shared.shown
        KeyCaps(text).opacity(shown ? 1 : 0).animation(calm ? nil : .quick, value: shown).accessibilityHidden(true)
    }
}

/// The same on the corner of a button, so that the button keeps its size.
private struct KeyBadge: View {
    let text: String?
    @Environment(\.accessibilityReduceMotion) private var calm

    var body: some View {
        let shown = KeyHints.shared.shown
        if let text {
            KeyCaps(text)
                .scaleEffect(shown || calm ? 1 : 0.8)
                .opacity(shown ? 1 : 0)
                .animation(calm ? nil : .quick, value: shown)
                .offset(x: 6, y: -9)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }
}

/// The one thing a screen is for.
struct MainButton: View {
    let title: String
    let keys: String
    /// grows with every use, by mouse or by key
    var used = 0
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 18)
                .frame(height: 42)
                .background(Color.accentColor, in: .rect(cornerRadius: Look.small))
        }
        .buttonStyle(PressStyle())
        .overlay(alignment: .topTrailing) { KeyBadge(text: keys) }
        .tapped(used)
    }
}

/// A small gray button; filled with the accent when it is on.
struct SmallButton: View {
    let title: String
    var keys: String?
    var icon: String?
    /// the same for several buttons that stand in a column
    var width: CGFloat?
    var on = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let icon { Image(systemName: icon).contentTransition(.symbolEffect(.replace)).symbolEffect(.bounce, value: icon) }
                Text(title).lineLimit(1)
            }
            .plate(on: on, width: width)
        }
        .buttonStyle(PressStyle())
        .overlay(alignment: .topTrailing) { KeyBadge(text: keys) }
        .springy(on)
        .springy(title)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// A link that opens in the browser; looks like a `SmallButton`.
struct LinkButton: View {
    let title: String
    let url: URL
    var width: CGFloat?

    var body: some View {
        Link(destination: url) {
            HStack(spacing: 6) {
                Text(title).lineLimit(1)
                Image(systemName: "arrow.up.right").font(.system(size: 10, weight: .semibold)).foregroundStyle(.secondary)
            }
            .plate(width: width)
        }
        .buttonStyle(PressStyle())
        .help(url.host() ?? "")
    }
}

/// The same as a line of a list, for cards that have many links.
struct LinkLine: View {
    let title: String
    let url: URL

    var body: some View {
        Link(destination: url) {
            HStack(spacing: 6) {
                Text(title).lineLimit(1)
                Spacer(minLength: 4)
                Image(systemName: "arrow.up.right").font(.system(size: 10, weight: .semibold)).foregroundStyle(.secondary)
            }
            .foregroundStyle(.primary)
            .frame(height: 28)
        }
        .buttonStyle(PressStyle())
        .help(url.host() ?? "")
    }
}

/// One fact about a game: its name small, the value below.
struct Fact<Value: View>: View {
    let name: String
    @ViewBuilder let value: () -> Value

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(name).font(.small).foregroundStyle(.secondary)
            value()
        }
    }
}

extension Fact where Value == FactText {
    init(name: String, text: String) { self.init(name: name) { FactText(text: text) } }
}

struct FactText: View {
    let text: String
    var body: some View { Text(text).fontWeight(.semibold).fixedSize(horizontal: false, vertical: true).textSelection(.enabled) }
}

/// The title of a card that folds with a click. The card remembers it for all games.
struct FoldTitle: View {
    let title: String
    var count: String?
    @Binding var folded: Bool

    var body: some View {
        Button { folded.toggle() } label: {
            HStack(spacing: 8) {
                Image(systemName: "chevron.down").font(.system(size: 12, weight: .bold)).foregroundStyle(.secondary)
                    .rotationEffect(.degrees(folded ? -90 : 0))
                Text(title).font(.cardTitle)
                if let count { Text(count).foregroundStyle(.secondary).monospacedDigit() }
                Spacer(minLength: 0)
            }
            .frame(height: 30)
            .contentShape(.rect)
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel("\(title), \(folded ? "folded" : "open")")
    }
}

/// Leads one step up; Esc does the same.
struct BackButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: "chevron.left")
                Text(title).lineLimit(1)
            }
            .font(.button)
            .foregroundStyle(.secondary)
            .frame(height: 22)
        }
        .buttonStyle(PressStyle())
    }
}

/// One of several things to choose from a menu; looks like a `SmallButton`.
struct ChoiceButton<Value: Hashable>: View {
    let title: String
    let options: [(value: Value, label: String)]
    @Binding var chosen: Value
    let width: CGFloat

    var body: some View {
        Menu {
            Picker(title, selection: $chosen) {
                ForEach(options, id: \.value) { Text($0.label).tag($0.value) }
            }
            .pickerStyle(.inline)
            .labelsHidden()
        } label: {
            HStack(spacing: 6) {
                Text(options.first { $0.value == chosen }?.label ?? "").lineLimit(1)
                Spacer(minLength: 0)
                Image(systemName: "chevron.up.chevron.down").font(.system(size: 10, weight: .semibold))
            }
            .plate(width: width)
        }
        .menuStyle(.button)
        .menuIndicator(.hidden)
        .buttonStyle(PressStyle())
        .accessibilityLabel(title)
    }
}

/// Light, as macOS, dark: one switch with three places, the plate slides to the chosen one.
struct ThemeSwitch: View {
    @Binding var chosen: Theme
    let width: CGFloat
    @Namespace private var plate

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Theme.allCases) { theme in
                let on = theme == chosen
                Button { chosen = theme } label: {
                    Image(systemName: theme.symbol)
                        .symbolEffect(.bounce, value: on)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(on ? AnyShapeStyle(.white) : AnyShapeStyle(.secondary))
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background {
                            if on { RoundedRectangle(cornerRadius: Look.small - 2).fill(Color.accentColor).matchedGeometryEffect(id: "plate", in: plate) }
                        }
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .help(theme.rawValue)
                .accessibilityLabel(theme.rawValue)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(2)
        .frame(width: width, height: 30)
        .background(.quaternary, in: .rect(cornerRadius: Look.small))
        .springy(chosen)
    }
}
