import SwiftUI

/// Who made the game and when, and where to read more. The links open in the browser.
struct DetailsCard: View {
    let page: StorePage
    let gameId: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("About the game").font(.system(size: 16, weight: .bold))
            fact("Genre", page.genres)
            makers("Developer", page.developers, .developer)
            // small studios publish their own games, once is enough
            if page.publishers != page.developers { makers("Publisher", page.publishers, .publisher) }
            fact("Released", [page.released])
            fact("Ways to play", page.modes)
            fact("Controller", [page.controller])
            if !page.languages.isEmpty { LanguageList(languages: page.languages) }
            Divider()
            VStack(alignment: .leading, spacing: 2) {
                ForEach(page.links, id: \.self) { link($0.name, $0.url) }
                if let news = URL(string: "https://store.steampowered.com/news/app/\(gameId)") {
                    link("Update history", news.appending(queryItems: [URLQueryItem(name: "updates", value: "true")]))
                    link("News", news)
                }
            }
        }
        .card()
    }

    @ViewBuilder private func fact(_ name: String, _ values: [String]) -> some View {
        let text = values.filter { !$0.isEmpty }.joined(separator: ", ")
        if !text.isEmpty {
            VStack(alignment: .leading, spacing: 2) {
                Text(name).font(.system(size: 12)).foregroundStyle(.secondary)
                Text(text).fontWeight(.semibold).fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
            }
        }
    }

    /// Each studio leads to its page in the store.
    @ViewBuilder private func makers(_ name: String, _ studios: [String], _ kind: Maker) -> some View {
        let studios = studios.filter { !$0.isEmpty }
        if !studios.isEmpty {
            VStack(alignment: .leading, spacing: 2) {
                Text(name).font(.system(size: 12)).foregroundStyle(.secondary)
                ForEach(studios, id: \.self) { studio in
                    if let url = kind.page(studio) {
                        Link(destination: url) {
                            HStack(alignment: .firstTextBaseline, spacing: 5) {
                                Text(studio).fontWeight(.semibold).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                                Image(systemName: "arrow.up.right").font(.system(size: 10, weight: .semibold)).foregroundStyle(.secondary)
                            }
                            .contentShape(.rect)
                        }
                        .foregroundStyle(.primary)
                        .help("Open the page of \(studio) in the store")
                    }
                }
            }
        }
    }

    private func link(_ name: String, _ url: URL) -> some View {
        Link(destination: url) {
            HStack(spacing: 6) {
                Text(name).lineLimit(1)
                Spacer(minLength: 4)
                Image(systemName: "arrow.up.right").font(.system(size: 11, weight: .semibold)).foregroundStyle(.secondary)
            }
            .frame(height: 28)
            .contentShape(.rect)
        }
        .foregroundStyle(.primary)
        .help(url.host() ?? "")
    }
}

/// Additions to the game; each opens its own page.
struct DLCCard: View {
    let model: AppModel
    let page: StorePage
    @State private var all = false
    @AppStorage("dlcFolded") private var folded = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                FoldTitle(title: "DLC", count: "\(max(page.dlcIds.count, page.dlc.count))", folded: $folded)
                if !folded, page.dlc.count > 5 { SmallButton(title: all ? "Show less" : "Show all") { all.toggle() } }
            }
            .frame(minHeight: 30)
            .padding(.bottom, folded ? 0 : 8)
            ForEach(folded ? [] : all ? page.dlc : Array(page.dlc.prefix(5))) { item in
                Divider()
                Button { model.open(from: item) } label: {
                    HStack(spacing: 14) {
                        Text(item.name).fontWeight(.semibold).lineLimit(1)
                        Spacer(minLength: 8)
                        if model.wishes(item.id) { Image(systemName: "heart.fill").foregroundStyle(.secondary).accessibilityLabel("In the wishlist") }
                        if Format.discount(item.price) > 0 { Text("−\(Format.discount(item.price))%").fontWeight(.semibold) }
                        Text(Format.price(item.price)).foregroundStyle(.secondary).monospacedDigit()
                    }
                    .frame(height: 44)
                }
                .buttonStyle(PressStyle())
                .transition(.opacity)
            }
        }
        .card()
        .springy(all)
        .springy(folded)
    }
}

/// Folded until asked for, some games have thirty.
struct LanguageList: View {
    let languages: [Language]
    @State private var open = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Button { open.toggle() } label: {
                HStack(spacing: 6) {
                    Text("Languages").fontWeight(.semibold)
                    Text("\(languages.count)").foregroundStyle(.secondary).monospacedDigit()
                    Spacer(minLength: 4)
                    Image(systemName: "chevron.down").font(.system(size: 11, weight: .semibold)).foregroundStyle(.secondary)
                        .rotationEffect(.degrees(open ? 180 : 0))
                }
                .frame(height: 28)
            }
            .buttonStyle(PressStyle())
            .accessibilityLabel(open ? "Hide languages" : "Show \(languages.count) languages")
            if open {
                ForEach(languages, id: \.self) { language in
                    HStack(spacing: 6) {
                        Text(language.name)
                        Spacer(minLength: 4)
                        if language.voiced {
                            Image(systemName: "speaker.wave.2.fill").font(.system(size: 11)).foregroundStyle(.secondary).help("Voiced").accessibilityLabel("Voiced")
                        }
                    }
                }
                .transition(.opacity)
            }
        }
        .springy(open)
    }
}
