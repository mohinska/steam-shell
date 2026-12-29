import SwiftUI

struct StoreView: View {
    let model: AppModel

    var body: some View {
        if let hit = model.hit {
            let page = model.pages[hit.id]
            ScrollView {
                VStack(alignment: .leading, spacing: Look.gap) {
                    DotPicture(image: model.art).frame(height: 264)
                    HStack(spacing: 24) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(hit.name).font(.system(size: 32, weight: .bold)).lineLimit(2).minimumScaleFactor(0.7)
                            price(page?.price ?? hit.price, free: page?.free ?? false)
                        }
                        Spacer(minLength: 0)
                        MainButton(title: model.actionTitle, keys: "⌘↩") { model.mainAction() }
                    }
                    .padding(.horizontal, 4)
                    if let page {
                        about(page)
                    } else {
                        Text(model.storeProblem ?? "Loading the page").foregroundStyle(.secondary).card()
                    }
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 24)
            }
            .navigationTitle("Store")
        } else {
            ContentUnavailableView {
                Label("Search the store", systemImage: "magnifyingglass")
            } description: {
                Text("Press ⌘K and type the name of a game.")
            } actions: {
                SmallButton(title: "Search", keys: "⌘K", on: true) { model.openPanel() }
            }
        }
    }

    private func price(_ price: Price?, free: Bool) -> some View {
        HStack(spacing: 8) {
            Text(Format.price(price, free: free)).fontWeight(.semibold)
            if let price, price.initial > price.final {
                Text(Format.price(price.initial, price.currency)).strikethrough().foregroundStyle(.secondary)
                Text("\((price.initial - price.final) * 100 / price.initial)% off").foregroundStyle(.secondary)
            }
        }
    }

    private func about(_ page: StorePage) -> some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(alignment: .top, spacing: 32) {
                Text(page.about).font(.system(size: 16)).lineSpacing(4).textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Grid(alignment: .leading, horizontalSpacing: 20, verticalSpacing: 9) {
                    fact("Genre", page.genres.prefix(2).joined(separator: ", "))
                    fact("Runs on Mac", page.mac ? "Yes" : "No")
                    if let count = page.achievements { fact("Achievements", "\(count)") }
                    fact("Released", page.released)
                }
                .fixedSize()
            }
            if !page.screenshots.isEmpty {
                ScrollView(.horizontal) {
                    HStack(spacing: 12) {
                        ForEach(page.screenshots.prefix(8), id: \.self) { url in
                            AsyncImage(url: url) { $0.resizable().aspectRatio(contentMode: .fill) } placeholder: { Look.card }
                                .frame(width: 284, height: 160)
                                .clipShape(.rect(cornerRadius: Look.small))
                        }
                    }
                }
                .scrollIndicators(.never)
                .accessibilityLabel("Screenshots")
            }
        }
        .card()
    }

    private func fact(_ name: String, _ value: String) -> some View {
        GridRow {
            Text(name).foregroundStyle(.secondary)
            Text(value).fontWeight(.semibold)
        }
    }
}
