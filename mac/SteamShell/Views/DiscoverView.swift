import SwiftUI

/// Games like those in the wishlist.
struct DiscoverView: View {
    @Bindable var model: AppModel

    var body: some View {
        if model.discovered.isEmpty {
            waiting
        } else {
            ScrollViewReader { scroll in
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        HStack(spacing: 10) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Discover").font(.system(size: 18, weight: .bold))
                                Text("Like the games you saved").foregroundStyle(.secondary)
                            }
                            Spacer()
                            if model.discovering { DotSpinner() }
                            SmallButton(title: "Runs on Mac", icon: "apple.logo", on: model.onlyMac) { model.onlyMac.toggle() }
                        }
                        .padding(.horizontal, 6)
                        .frame(minHeight: 44)
                        if model.shownDiscoveries.isEmpty {
                            Text("None of these run on a Mac.").foregroundStyle(.secondary).card()
                        } else {
                            cards
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 24)
                    .springy(model.onlyMac)
                }
                .onChange(of: model.hitId) { _, id in if let id { scroll.scrollTo(id) } }
            }
            .navigationTitle("Discover")
        }
    }

    private var cards: some View {
        Cards(model: model, group: .discover, card: 200, gap: 14) {
            ForEach(model.shownDiscoveries) { item in
                Card(title: item.hit.name, urls: pictures(item.hit), seed: item.id, shape: 460.0 / 215, chosen: item.id == model.hitId) {
                    model.open(discovered: item.id)
                } note: {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(item.reason)
                        HStack(spacing: 6) {
                            Text(Format.price(item.hit.price))
                            if Format.discount(item.hit.price) > 0 { Text("−\(Format.discount(item.hit.price))%").fontWeight(.semibold).foregroundStyle(.primary) }
                            Spacer(minLength: 0)
                            if model.wishes(item.id) { Image(systemName: "heart.fill").accessibilityLabel("In the wishlist") }
                            if item.hit.mac { Image(systemName: "apple.logo").accessibilityLabel("Runs on Mac") }
                        }
                        .monospacedDigit()
                    }
                }
            }
        }
    }

    @ViewBuilder private var waiting: some View {
        if model.discovering {
            VStack(spacing: 16) {
                ScenePlayer(scene: .beam).frame(width: 520, height: 163)
                Text("Looking for games you may like").font(.system(size: 20, weight: .bold))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            VStack(spacing: 16) {
                ScenePlayer(scene: .moth).frame(width: 520, height: 163)
                Text(model.discoverProblem ?? "Nothing to go by yet").font(.system(size: 20, weight: .bold))
                Text("Save a few games with W, and similar ones will show up here.").foregroundStyle(.secondary)
                SmallButton(title: "Try again") { model.discover(again: true) }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func pictures(_ hit: StoreHit) -> [URL] {
        let header = URL(string: "https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/\(hit.id)/header.jpg")
        return model.sample ? [] : [hit.image, header].compactMap { $0 }
    }
}
