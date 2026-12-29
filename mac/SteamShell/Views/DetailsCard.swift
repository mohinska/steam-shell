import SwiftUI

/// Who made the game and when, and where to read more. The links open in the browser.
struct DetailsCard: View {
    let page: StorePage
    let gameId: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("About the game").font(.system(size: 16, weight: .bold))
            fact("Genre", page.genres)
            fact("Developer", page.developers)
            // small studios publish their own games, once is enough
            if page.publishers != page.developers { fact("Publisher", page.publishers) }
            fact("Released", [page.released])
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
