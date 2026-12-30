import SwiftUI

/// ⌘K: one field for the library, the store and the commands.
struct PanelView: View {
    @Bindable var model: AppModel
    @FocusState private var typing: Bool
    /// the line was chosen by the pointer, so there is no need to scroll to it
    @State private var pointed = false
    /// when the arrows last chose a line
    @State private var moved = Date.distantPast
    @Environment(\.accessibilityReduceMotion) private var calm

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                TextField("Find a game or command", text: $model.query)
                    .textFieldStyle(.plain)
                    .font(.system(size: 20, weight: .medium))
                    .focused($typing)
                if model.searching { DotSpinner() }
                SmallButton(title: "Close", keys: "Esc") { model.closePanel() }
            }
            .padding(.horizontal, 20)
            .frame(height: 62)
            Divider()
            results.padding(10).animation(calm ? nil : .easeOut(duration: 0.1), value: model.highlighted)
            if KeyHints.shared.shown {
                Divider()
                HStack(spacing: 20) {
                    hint("↑↓", "move")
                    hint("↩", "open")
                    hint("⌘↩", "play")
                    hint("⌥↩", inStore ? "wishlist" : "achievements")
                    Spacer()
                }
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 20)
                .frame(height: 40)
                .transition(.opacity)
            }
        }
        .animation(calm ? nil : .quick, value: KeyHints.shared.shown)
        .background(.regularMaterial, in: .rect(cornerRadius: 14))
        .overlay { RoundedRectangle(cornerRadius: 14).strokeBorder(.separator) }
        .shadow(color: .black.opacity(0.3), radius: 30, y: 16)
        .frame(maxWidth: 680)
        .padding(.horizontal, 20)
        .padding(.top, 96)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .defaultFocus($typing, true)
        .task { // the window refuses while the panel is only appearing, and then `typing` falls back to false
            for _ in 0..<10 {
                typing = true
                try? await Task.sleep(for: .milliseconds(30))
                if Task.isCancelled { return }
                if typing { // the last query is selected: typing replaces it, an arrow or Enter goes on with it
                    if !model.query.isEmpty { (NSApp.keyWindow?.firstResponder as? NSText)?.selectAll(nil) }
                    return
                }
            }
        }
        .accessibilityAddTraits(.isModal)
    }

    private func hint(_ keys: String, _ what: String) -> some View {
        HStack(spacing: 6) {
            KeyCaps(keys)
            Text(what)
        }
    }

    /// the highlighted row is a game of the store
    private var inStore: Bool {
        let rows = model.rows
        guard rows.indices.contains(model.highlighted), case .store = rows[model.highlighted].kind else { return false }
        return true
    }

    @ViewBuilder private var results: some View {
        let rows = model.rows
        if rows.isEmpty {
            if model.searching {
                ScenePlayer(scene: .beam).frame(height: 190).accessibilityLabel("Looking in the store")
            } else {
                Text("Nothing found. Try a shorter word.")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
                    .padding(.horizontal, 10)
            }
        } else {
            ScrollViewReader { scroll in
                ScrollView {
                    LazyVStack(spacing: 2) {
                        ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in line(row, index) }
                    }
                }
                .frame(height: min(CGFloat(rows.count) * 48 - 2, 430)) // nine lines, the last one cut to show that there are more
                .onChange(of: model.highlighted) { _, index in
                    if pointed { pointed = false; return }
                    moved = .now
                    if rows.indices.contains(index) { scroll.scrollTo(rows[index].id) }
                }
            }
        }
    }

    private func line(_ row: PanelRow, _ index: Int) -> some View {
        let chosen = index == model.highlighted
        return Button { model.choose(row) } label: {
            HStack(spacing: 12) {
                picture(row)
                Text(row.title).font(.system(size: 15, weight: .semibold)).lineLimit(1)
                Spacer(minLength: 8)
                note(row, chosen: chosen)
            }
            .foregroundStyle(chosen ? AnyShapeStyle(.white) : AnyShapeStyle(.primary))
            .padding(.horizontal, 10)
            .frame(height: 46)
            .background(chosen ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(.clear), in: .rect(cornerRadius: 9))
        }
        .buttonStyle(PressStyle())
        .onHover { over in
            // the lines also pass under a still pointer when the arrows scroll them
            guard over, !chosen, Date.now.timeIntervalSince(moved) > 0.4 else { return }
            pointed = true
            model.highlight(index)
        }
    }

    /// Commands have their key here; the others say something about the game.
    @ViewBuilder private func note(_ row: PanelRow, chosen: Bool) -> some View {
        switch row.kind {
        case .screen, .refresh: Keys(row.note)
        case .game, .mac, .store: Text(row.note).font(.system(size: 13)).opacity(chosen ? 1 : 0.65)
        }
    }

    @ViewBuilder private func picture(_ row: PanelRow) -> some View {
        switch row.kind {
        case .game(let game): Thumb(url: game.iconURL, seed: game.id)
        case .mac(let game): AppIcon(path: game.path).frame(width: 32, height: 32)
        case .store(let hit): Thumb(url: hit.image, seed: hit.id)
        case .screen, .refresh: Image(systemName: "command").frame(width: 32, height: 32)
        }
    }
}
