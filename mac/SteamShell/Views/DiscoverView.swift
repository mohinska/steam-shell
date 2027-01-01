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
                    VStack(alignment: .leading, spacing: Look.gap) {
                        if !model.followed.isEmpty { FollowedRow(model: model).padding(.horizontal, Look.ring) }
                        if model.shownDiscoveries.isEmpty {
                            Text("None of these run on a Mac.").foregroundStyle(.secondary).card().padding(.horizontal, Look.ring)
                        } else {
                            cards
                        }
                    }
                    .padding(.horizontal, Look.edge - Look.ring)
                    .padding(.top, 6)
                    .padding(.bottom, Look.edge)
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
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Discover").font(.groupTitle)
                Text("Like the games you saved").foregroundStyle(.secondary)
            }
            Spacer()
            if model.discovering { DotSpinner() }
            SmallButton(title: "New games", keys: "⌘R", icon: "arrow.clockwise") { model.discover(again: true) }
            SmallButton(title: "Runs on Mac", icon: "apple.logo", on: model.onlyMac) { model.onlyMac.toggle() }
        }
        .frame(minHeight: 44)
        .padding(.horizontal, Look.edge)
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
                Text("Looking for games you may like").font(.groupTitle)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            VStack(spacing: 16) {
                ScenePlayer(scene: .moth).frame(width: 520, height: 163)
                Text(model.discoverProblem ?? "Nothing to go by yet").font(.groupTitle)
                Text("Save a few games with W, and similar ones will show up here.").foregroundStyle(.secondary)
                SmallButton(title: "Try again") { model.discover(again: true) }
                if !model.followed.isEmpty { FollowedRow(model: model).frame(maxWidth: Look.main).padding(.top, 12) }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

/// The studios that are followed on Steam; each leads to its games.
struct FollowedRow: View {
    let model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text("Studios you follow").font(.groupTitle)
                Text("\(model.followed.count)").foregroundStyle(.secondary).monospacedDigit()
            }
            ScrollView(.horizontal) {
                LazyHStack(spacing: Look.gap) {
                    ForEach(model.followed) { studio in
                        Button { model.open(studio: .init(kind: .followed, name: studio.name)) } label: {
                            HStack(spacing: 10) {
                                AsyncImage(url: studio.picture) { $0.resizable().aspectRatio(contentMode: .fit) } placeholder: { SpritePicture(seed: studio.id) }
                                    .frame(width: 36, height: 36)
                                    .clipShape(.rect(cornerRadius: 4))
                                    .accessibilityHidden(true)
                                Text(studio.name).fontWeight(.semibold).lineLimit(1)
                            }
                            .padding(.leading, 8)
                            .padding(.trailing, 14)
                            .frame(height: 52)
                            .background(Look.card, in: .rect(cornerRadius: Look.corner))
                        }
                        .buttonStyle(PressStyle())
                    }
                }
            }
            .scrollIndicators(.never)
            .frame(height: 52) // without it the row takes all the height it is offered
        }
        .padding(.bottom, 8)
    }
}
