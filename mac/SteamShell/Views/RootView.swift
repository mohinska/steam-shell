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
                    Sidebar(model: model).navigationSplitViewColumnWidth(min: 190, ideal: 230, max: 300)
                } detail: {
                    ZStack {
                        screen.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                            .transition(.opacity.combined(with: .scale(scale: calm ? 1 : 0.985)))
                    }
                    .animation(calm ? nil : .easeOut(duration: 0.18), value: model.screen)
                }
            }
        }
        .overlay {
            if model.panelOpen { PanelView(model: model).transition(.opacity.combined(with: .scale(scale: calm ? 1 : 0.95, anchor: .top))) }
        }
        .overlay {
            if model.closeUp, let item = model.achievement { CloseUpView(model: model, item: item).transition(.opacity.combined(with: .scale(scale: calm ? 1 : 0.94))) }
        }
        .overlay {
            if let photo = model.photo { PhotoView(model: model, index: photo).transition(.opacity.combined(with: .scale(scale: calm ? 1 : 0.96))) }
        }
        .animation(calm ? nil : .bounce, value: model.photo == nil)
        .sheet(isPresented: signingIn) { SignInView(model: model) }
        .animation(calm ? nil : .spring(duration: 0.22, bounce: 0.2), value: model.panelOpen)
        .animation(calm ? nil : .bounce, value: model.closeUp)
    }

    private var signingIn: Binding<Bool> {
        Binding(get: { model.signingIn }, set: { if !$0, model.signingIn { model.cancelSignIn() } })
    }

    @ViewBuilder private var screen: some View {
        switch model.screen {
        case .library: LibraryView(model: model)
        case .game: GameView(model: model)
        case .achievements: AchievementsView(model: model)
        case .page: PageView(model: model)
        case .mac: MacGameView(model: model)
        case .discover: DiscoverView(model: model)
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
            tab("Discover", "⌘2", .discover)
            tab("Account", "⌘3", .account)

            Spacer()

            if model.busy { ScenePlayer(scene: .run).frame(height: 62).transition(.opacity.combined(with: .move(edge: .bottom))) }

            Text(model.status)
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .lineLimit(3)
                .contentTransition(.opacity)
                .springy(model.status)
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
        }
        .padding(.horizontal, 10)
        .springy(model.busy)
    }

    private func tab(_ title: String, _ keys: String, _ screen: Screen) -> some View {
        let on = switch screen {
        case .discover, .account: model.screen == screen
        default: model.screen != .discover && model.screen != .account
        }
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
        .springy(on)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}
