import SwiftUI

/// One game of the store.
struct PageView: View {
    let model: AppModel

    var body: some View {
        if let hit = model.hit {
            let page = model.pages[hit.id]
            ScrollView {
                VStack(alignment: .leading, spacing: Look.gap) {
                    BackButton(title: model.backTitle) { model.leavePage() }
                    HeroPicture(model: model, id: hit.id, other: page?.header)
                    HStack(spacing: 24) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(hit.name).font(.pageTitle).lineLimit(2).minimumScaleFactor(0.7)
                            HStack(spacing: 12) {
                                RatingNote(summary: model.reviews[hit.id]?.summary)
                                price(page?.price ?? hit.price, free: page?.free ?? false)
                            }
                        }
                        Spacer(minLength: 0)
                        if let page { SystemIcons(platforms: page.platforms) }
                        if !model.owns(hit.id) {
                            VStack(spacing: 8) {
                                SmallButton(title: model.wishes(hit.id) ? "In wishlist" : "Add to wishlist", keys: "W",
                                            icon: model.wishes(hit.id) ? "heart.fill" : "heart", width: Look.wide) { model.toggleWish(hit) }
                                if let page, let demo = page.demo {
                                    SmallButton(title: model.hasDemo(demo) ? "Play the demo" : "Try the demo",
                                                icon: model.hasDemo(demo) ? "play.fill" : "arrow.down.circle", width: Look.wide) { model.openDemo(of: page) }
                                }
                            }
                        }
                        MainButton(title: model.actionTitle, keys: "⌘↩", used: model.used) { model.mainAction() }
                    }
                    if let page {
                        HStack(alignment: .top, spacing: Look.gap) {
                            VStack(spacing: Look.gap) {
                                about(page)
                                ReviewsCard(model: model, gameId: page.id).id(page.id)
                                if !page.dlc.isEmpty { DLCCard(model: model, page: page).id(page.id) }
                                if !page.requirements.systems.isEmpty { RequirementsCard(requirements: page.requirements).id(page.id) }
                            }
                            .frame(maxWidth: Look.main)
                            DetailsCard(model: model, page: page, gameId: page.id).id(page.id).frame(width: Look.side)
                        }
                        SimilarCard(model: model, gameId: page.id).id(page.id).frame(maxWidth: Look.main + Look.gap + Look.side)
                    } else {
                        if let problem = model.storeProblem {
                            Text(problem).foregroundStyle(.secondary).card()
                        } else {
                            ScenePlayer(scene: .dive).frame(maxWidth: Look.main).frame(height: 200)
                        }
                    }
                }
                .page()
            }
            .navigationTitle(hit.name)
        }
    }

    private func price(_ price: Price?, free: Bool) -> some View {
        HStack(spacing: 8) {
            Text(Format.price(price, free: free)).fontWeight(.semibold)
            if let price, Format.discount(price) > 0 {
                Text(Format.price(price.initial, price.currency)).strikethrough().foregroundStyle(.secondary)
                Text("\(Format.discount(price))% off").foregroundStyle(.secondary)
            }
        }
    }

    private func about(_ page: StorePage) -> some View {
        VStack(alignment: .leading, spacing: Look.gap) {
            Text(page.about).font(.reading).lineSpacing(4).textSelection(.enabled)
            if !page.photos.isEmpty { PhotoStrip(model: model, photos: page.photos) }
        }
        .card()
    }
}

/// Small photos in a row; a click shows one over the whole window.
struct PhotoStrip: View {
    let model: AppModel
    let photos: [StorePage.Photo]

    var body: some View {
        ScrollView(.horizontal) {
            LazyHStack(spacing: Look.gap) {
                ForEach(Array(photos.enumerated()), id: \.element) { index, photo in
                    Button { model.open(photo: index) } label: {
                        AsyncImage(url: photo.small) { $0.resizable().aspectRatio(contentMode: .fill) } placeholder: { Look.card }
                            .frame(width: 284, height: 160)
                            .clipShape(.rect(cornerRadius: Look.small))
                    }
                    .buttonStyle(PressStyle())
                    .accessibilityLabel("Photo \(index + 1) of \(photos.count)")
                }
            }
        }
        .scrollIndicators(.never)
        .frame(height: 160) // of the photos: without it the row takes all the height it is offered
    }
}

/// The photos of a page over the whole window.
struct PhotoView: View {
    let model: AppModel
    let index: Int

    var body: some View {
        let photos = model.photos
        ZStack(alignment: .bottom) {
            if photos.indices.contains(index) {
                AsyncImage(url: photos[index].full) { image in
                    image.resizable().aspectRatio(contentMode: .fit)
                } placeholder: { // the small one until the big one is there
                    AsyncImage(url: photos[index].small) { $0.resizable().aspectRatio(contentMode: .fit) } placeholder: { DotSpinner(side: 28) }
                }
                .id(index)
                .transition(.opacity)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(.top, 40)
                .padding(.bottom, 70)
                .padding(.horizontal, 24)
                .onTapGesture { model.move(.right) }
                .accessibilityLabel("Photo \(index + 1) of \(photos.count)")
                HStack(spacing: 8) {
                    SmallButton(title: "Previous", keys: "←") { model.move(.left) }
                    Text("\(index + 1) / \(photos.count)").monospacedDigit().frame(minWidth: 60)
                    SmallButton(title: "Next", keys: "→") { model.move(.right) }
                    SmallButton(title: "Close", keys: "Esc") { model.closePhoto() }
                }
                .padding(.bottom, 20)
            }
        }
        .springy(index)
        .environment(\.colorScheme, .dark)
        .foregroundStyle(.white)
        .accessibilityAddTraits(.isModal)
    }
}
