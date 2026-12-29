import SwiftUI

/// Colours, sizes and buttons that all screens share. The colours are those of macOS, so both themes and the
/// accent of the system come for free; red marks only the last achievement.
enum Look {
    static let card = Color(nsColor: .quaternarySystemFill)
    static let last = Color(nsColor: .systemRed)
    static let corner: CGFloat = 12
    static let small: CGFloat = 8
    static let gap: CGFloat = 14
}

extension Animation {
    static let bounce = Animation.spring(duration: 0.32, bounce: 0.25)
}

extension View {
    func card(padding: CGFloat = 20) -> some View {
        self.padding(padding)
            .frame(maxWidth: .infinity, alignment: .topLeading)
            .background(Look.card, in: .rect(cornerRadius: Look.corner))
    }
}

/// Gives way when pressed.
struct PressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var calm

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .contentShape(.rect)
            .scaleEffect(configuration.isPressed && !calm ? 0.97 : 1)
            .opacity(configuration.isPressed ? 0.8 : 1)
            .animation(.bounce, value: configuration.isPressed)
    }
}

struct Keys: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View { Text(text).font(.system(size: 12, weight: .medium)).opacity(0.75) }
}

/// The one thing a screen is for.
struct MainButton: View {
    let title: String
    let keys: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Text(title).font(.system(size: 15, weight: .semibold))
                Keys(keys)
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 18)
            .frame(height: 42)
            .background(Color.accentColor, in: .rect(cornerRadius: 10))
        }
        .buttonStyle(PressStyle())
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
                if let icon { Image(systemName: icon) }
                Text(title).font(.system(size: 13, weight: .semibold))
                if let keys { Keys(keys) }
            }
            .foregroundStyle(on ? AnyShapeStyle(.white) : AnyShapeStyle(.primary))
            .padding(.horizontal, 12)
            .frame(width: width, height: 30)
            .background(on ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(.quaternary), in: .rect(cornerRadius: Look.small))
        }
        .buttonStyle(PressStyle())
        .accessibilityAddTraits(on ? .isSelected : [])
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
                Keys("Esc")
            }
            .font(.system(size: 13, weight: .semibold))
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
                Text(options.first { $0.value == chosen }?.label ?? "").font(.system(size: 13, weight: .semibold)).lineLimit(1)
                Spacer(minLength: 0)
                Image(systemName: "chevron.up.chevron.down").font(.system(size: 10, weight: .semibold))
            }
            .padding(.horizontal, 12)
            .frame(width: width, height: 30)
            .background(.quaternary, in: .rect(cornerRadius: Look.small))
        }
        .menuStyle(.button)
        .menuIndicator(.hidden)
        .buttonStyle(PressStyle())
        .accessibilityLabel(title)
    }
}
