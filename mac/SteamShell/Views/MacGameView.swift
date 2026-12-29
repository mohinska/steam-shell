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
                    HStack(alignment: .top, spacing: Look.gap) {
                        if let page = model.macPages[game.id] { StoreText(model: model, page: page).id(game.id).frame(maxWidth: 640) }
                        facts(game, model.macPages[game.id]).frame(width: 250)
                    }
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 24)
            }
            .navigationTitle(game.name)
        }
    }

    private func facts(_ game: MacGame, _ page: AppStorePage?) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("About the game").font(.system(size: 16, weight: .bold))
            if let page {
                if let rating = page.rating { fact("Rating", String(format: "%.1f of 5", rating) + ", \(page.ratings) ratings") }
                fact("Genre", page.genres.joined(separator: ", "))
                fact("Developer", page.developer)
                fact("Released", page.released.map(Format.day) ?? "")
                fact("Updated", page.updated.map(Format.day) ?? "")
                fact("Size", page.size > 0 ? Format.size(page.size) : "")
            } else {
                fact("Genre", game.kind)
            }
            fact("Version", game.version)
            fact("From", game.fromAppStore ? "App Store" : "Outside the App Store")
            if let page, !page.languages.isEmpty { LanguageList(languages: page.languages.map { Language(name: $0, voiced: false) }) }
            Divider()
            if let link = page?.link { Link("View in the App Store", destination: link) }
            if let site = page?.website { Link("Website", destination: site) }
            SmallButton(title: "Show in Finder", width: 210) { model.showInFinder(game) }
            SmallButton(title: "Remove from library", width: 210) { model.remove(game) }
        }
        .card()
    }

    @ViewBuilder private func fact(_ name: String, _ value: String) -> some View {
        if !value.isEmpty {
            VStack(alignment: .leading, spacing: 2) {
                Text(name).font(.system(size: 12)).foregroundStyle(.secondary)
                Text(value).fontWeight(.semibold).fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
            }
        }
    }
}

/// Photos, the description and what is new, as the App Store has them.
private struct StoreText: View {
    let model: AppModel
    let page: AppStorePage
    @State private var all = false

    var body: some View {
        VStack(spacing: Look.gap) {
            VStack(alignment: .leading, spacing: 16) {
                if !page.photos.isEmpty { PhotoStrip(model: model, photos: page.photos) }
                Text(page.about).font(.system(size: 15)).lineSpacing(4).lineLimit(all ? nil : 6).textSelection(.enabled)
                SmallButton(title: all ? "Show less" : "Show more") { all.toggle() }
            }
            .card()
            .springy(all)
            if !page.news.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    Text("What is new").font(.system(size: 16, weight: .bold))
                    Text(page.news).lineSpacing(3).lineLimit(12).textSelection(.enabled)
                }
                .card()
            }
        }
    }
}
