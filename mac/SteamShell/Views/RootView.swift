import SwiftUI

struct RootView: View {
    @Bindable var model: AppModel
    @Environment(\.accessibilityReduceMotion) private var calm

    var body: some View {
        Group {
            if model.connecting {
                ConnectView(model: model)
            } else {
                NavigationSplitView {
                    Sidebar(model: model).navigationSplitViewColumnWidth(min: 230, ideal: 272, max: 360)
                } detail: {
                    screen.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                }
            }
        }
        .overlay {
            if model.panelOpen { PanelView(model: model).transition(.opacity.combined(with: .scale(scale: calm ? 1 : 0.98))) }
        }
        .animation(calm ? nil : .easeOut(duration: 0.12), value: model.panelOpen)
    }

    @ViewBuilder private var screen: some View {
        switch model.screen {
        case .library: LibraryView(model: model)
        case .achievements: AchievementsView(model: model)
        case .store: StoreView(model: model)
        case .account: AccountView(model: model)
        }
    }
}

struct Sidebar: View {
    let model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Button { model.openPanel() } label: {
                HStack {
                    Text("Search")
                    Spacer()
                    Keys("⌘K")
                }
                .foregroundStyle(.secondary)
                .padding(.horizontal, 10)
                .frame(height: 32)
                .background(.quaternary, in: .rect(cornerRadius: Look.small))
            }
            .buttonStyle(PressStyle())
            .padding(.bottom, 8)

            tab("Library", "⌘1", .library)
            tab("Store", "⌘2", .store)
            tab("Account", "⌘3", .account)

            HStack {
                Text(inStore ? "Store results" : "Recently played")
                Spacer()
                Text("\(inStore ? model.hits.count : model.games.count)")
            }
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 10)
            .padding(.top, 16)
            .padding(.bottom, 4)

            list

            Text(model.status)
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .lineLimit(3)
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
        }
        .padding(.horizontal, 10)
    }

    private var inStore: Bool { model.screen == .store }

    private var list: some View {
        ScrollViewReader { scroll in
            ScrollView {
                LazyVStack(spacing: 2) {
                    if inStore {
                        ForEach(model.hits) { hit in
                            Row(title: hit.name, note: model.owns(hit.id) ? "Owned" : Format.price(hit.price), icon: hit.image, seed: hit.id,
                                chosen: hit.id == model.hitId) { model.select(hit: hit.id) }
                        }
                    } else {
                        ForEach(model.games) { game in
                            Row(title: game.name, note: count(game), icon: game.iconURL, seed: game.id,
                                chosen: game.id == model.gameId && model.screen != .account) { model.select(game: game.id) }
                        }
                    }
                }
            }
            .scrollIndicators(.never)
            .onChange(of: model.gameId) { _, id in if let id { scroll.scrollTo(id) } }
            .onChange(of: model.hitId) { _, id in if let id { scroll.scrollTo(id) } }
        }
    }

    private func count(_ game: Game) -> String {
        guard let set = model.achievements[game.id], set.total > 0 else { return "" }
        return "\(set.doneCount)/\(set.total)"
    }

    private func tab(_ title: String, _ keys: String, _ screen: Screen) -> some View {
        let on = model.screen == screen || (screen == .library && model.screen == .achievements)
        return Button { model.go(screen) } label: {
            HStack {
                Text(title).fontWeight(on ? .semibold : .medium)
                Spacer()
                Keys(keys).foregroundStyle(.secondary)
            }
            .font(.system(size: 14))
            .padding(.horizontal, 10)
            .frame(height: 32)
            .background(on ? AnyShapeStyle(.quaternary) : AnyShapeStyle(.clear), in: .rect(cornerRadius: Look.small))
        }
        .buttonStyle(PressStyle())
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

private struct Row: View {
    let title: String
    let note: String
    let icon: URL?
    let seed: Int
    let chosen: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Thumb(url: icon, seed: seed, side: 30)
                Text(title).font(.system(size: 14, weight: .medium)).lineLimit(1)
                Spacer(minLength: 6)
                Text(note).font(.system(size: 12)).monospacedDigit().opacity(chosen ? 1 : 0.65)
            }
            .foregroundStyle(chosen ? AnyShapeStyle(.white) : AnyShapeStyle(.primary))
            .padding(.horizontal, 8)
            .frame(height: 44)
            .background(chosen ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(.clear), in: .rect(cornerRadius: 9))
        }
        .buttonStyle(PressStyle())
        .accessibilityAddTraits(chosen ? .isSelected : [])
    }
}
