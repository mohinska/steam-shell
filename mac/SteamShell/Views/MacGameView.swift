import SwiftUI

/// The icon of an app, as Finder shows it.
struct AppIcon: View {
    let path: String

    var body: some View {
        Image(nsImage: NSWorkspace.shared.icon(forFile: path)).resizable().aspectRatio(contentMode: .fit).accessibilityHidden(true)
    }
}

/// A game that is on this Mac without Steam.
struct MacGameView: View {
    let model: AppModel

    var body: some View {
        if let game = model.macGame {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    BackButton(title: "Library") { model.go(.library) }
                    HStack(spacing: 28) {
                        AppIcon(path: game.path).frame(width: 160, height: 160)
                        VStack(alignment: .leading, spacing: 6) {
                            Text(game.name).font(.system(size: 32, weight: .bold)).lineLimit(2).minimumScaleFactor(0.7)
                            Text(Format.played(game.lastUsed)).foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 0)
                        MainButton(title: "Play", keys: "⌘↩", used: model.used) { model.mainAction() }
                    }
                    VStack(alignment: .leading, spacing: 14) {
                        if !game.kind.isEmpty { fact("Genre", game.kind) }
                        if !game.version.isEmpty { fact("Version", game.version) }
                        fact("From", game.fromAppStore ? "App Store" : "Outside the App Store")
                        HStack(spacing: 8) {
                            SmallButton(title: "Show in Finder") { model.showInFinder(game) }
                            SmallButton(title: "Remove from library") { model.remove(game) }
                        }
                    }
                    .card()
                    .frame(maxWidth: 640)
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 24)
            }
            .navigationTitle(game.name)
        }
    }

    private func fact(_ name: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(name).font(.system(size: 12)).foregroundStyle(.secondary)
            Text(value).fontWeight(.semibold).textSelection(.enabled)
        }
    }
}
