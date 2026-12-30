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
                        if model.shownDiscoveries.isEmpty {
                            Text("None of these run on a Mac.").foregroundStyle(.secondary).card()
                        } else {
                            cards
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 6)
                    .padding(.bottom, 24)
                    .springy(model.onlyMac)
                    .springy(model.discovered.first?.id)
                }
                .safeAreaInset(edge: .top, spacing: 0) { header }
                .onChange(of: model.hitId) { _, id in if let id { scroll.scrollTo(id) } }
            }
            .navigationTitle("Discover")
        }
    }

    /// Stays at the top while the games scroll under it.
    private var header: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Discover").font(.system(size: 18, weight: .bold))
                Text("Like the games you saved").foregroundStyle(.secondary)
            }
            Spacer()
            if model.discovering { DotSpinner() }
            SmallButton(title: "New games", keys: "⌘R", icon: "arrow.clockwise") { model.discover(again: true) }
            SmallButton(title: "Runs on Mac", icon: "apple.logo", on: model.onlyMac) { model.onlyMac.toggle() }
        }
        .frame(minHeight: 44)
        .padding(.horizontal, 26)
        .padding(.bottom, 8)
        .background(.bar)
        .springy(model.onlyMac)
    }

    private var cards: some View {
        Cards(model: model, group: .discover, card: 200, gap: 14) {
            ForEach(model.shownDiscoveries) { item in
                Card(title: item.hit.name, urls: model.headers(of: item.hit), seed: item.id, shape: 460.0 / 215, chosen: item.id == model.hitId) {
                    model.open(discovered: item.id)
                } note: {
                    HStack(spacing: 6) { // the reason gives way, the price is always whole
                        Text(item.reason).help(item.reason)
                        Spacer(minLength: 4)
                        StoreNote(model: model, hit: item.hit, atEnd: true).fixedSize()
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
}
