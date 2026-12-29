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
                    screen.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                }
            }
        }
        .overlay {
            if model.panelOpen { PanelView(model: model).transition(.opacity.combined(with: .scale(scale: calm ? 1 : 0.98))) }
        }
        .overlay {
            if model.closeUp, let item = model.achievement { CloseUpView(model: model, item: item).transition(.opacity) }
        }
        .overlay {
            if let photo = model.photo { PhotoView(model: model, index: photo).transition(.opacity) }
        }
        .animation(calm ? nil : .easeOut(duration: 0.12), value: model.photo == nil)
        .sheet(isPresented: signingIn) { SignInView(model: model) }
        .animation(calm ? nil : .easeOut(duration: 0.12), value: model.panelOpen)
        .animation(calm ? nil : .easeOut(duration: 0.12), value: model.closeUp)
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
            tab("Account", "⌘2", .account)

            Spacer()

            Text(model.status)
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .lineLimit(3)
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
        }
        .padding(.horizontal, 10)
    }

    private func tab(_ title: String, _ keys: String, _ screen: Screen) -> some View {
        let on = (model.screen == .account) == (screen == .account)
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
