import SwiftUI

/// One game of the store.
struct PageView: View {
    let model: AppModel

    var body: some View {
        if let hit = model.hit {
            let page = model.pages[hit.id]
            ScrollView {
                VStack(alignment: .leading, spacing: Look.gap) {
                    BackButton(title: "Library") { model.go(.library) }
                    DotPicture(image: model.art).frame(height: 264)
                    HStack(spacing: 24) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(hit.name).font(.system(size: 32, weight: .bold)).lineLimit(2).minimumScaleFactor(0.7)
                            price(page?.price ?? hit.price, free: page?.free ?? false)
                        }
                        Spacer(minLength: 0)
                        if !model.owns(hit.id) {
                            SmallButton(title: model.wishes(hit.id) ? "In wishlist" : "Add to wishlist", keys: "W",
                                        icon: model.wishes(hit.id) ? "heart.fill" : "heart") { model.toggleWish(hit) }
                        }
                        MainButton(title: model.actionTitle, keys: "⌘↩") { model.mainAction() }
                    }
                    .padding(.horizontal, 4)
                    if let page {
                        about(page)
                        if !page.requirements.systems.isEmpty { RequirementsCard(requirements: page.requirements).id(page.id) }
                    } else {
                        Text(model.storeProblem ?? "Loading the page").foregroundStyle(.secondary).card()
                    }
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 24)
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
        VStack(alignment: .leading, spacing: 20) {
            HStack(alignment: .top, spacing: 32) {
                Text(page.about).font(.system(size: 16)).lineSpacing(4).textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Grid(alignment: .leading, horizontalSpacing: 20, verticalSpacing: 9) {
                    fact("Genre", page.genres.prefix(2).joined(separator: ", "))
                    fact("Available on", page.platforms.names)
                    if let count = page.achievements { fact("Achievements", "\(count)") }
                    fact("Released", page.released)
                }
                .fixedSize()
            }
            if !page.photos.isEmpty {
                ScrollView(.horizontal) {
                    LazyHStack(spacing: 12) {
                        ForEach(Array(page.photos.enumerated()), id: \.element) { index, photo in
                            Button { model.open(photo: index) } label: { AsyncImage(url: photo.small) { $0.resizable().aspectRatio(contentMode: .fill) } placeholder: { Look.card }
                                .frame(width: 284, height: 160)
                                .clipShape(.rect(cornerRadius: Look.small))
                            }
                            .buttonStyle(PressStyle())
                            .accessibilityLabel("Photo \(index + 1) of \(page.photos.count)")
                        }
                    }
                }
                .scrollIndicators(.never)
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

/// The photos of a page over the whole window.
struct PhotoView: View {
    let model: AppModel
    let index: Int

    var body: some View {
        let photos = model.photos
        ZStack(alignment: .bottom) {
            Color.black.opacity(0.92).ignoresSafeArea().onTapGesture { model.closePhoto() }.accessibilityHidden(true)
            if photos.indices.contains(index) {
                AsyncImage(url: photos[index].full) { image in
                    image.resizable().aspectRatio(contentMode: .fit)
                } placeholder: { // the small one until the big one is there
                    AsyncImage(url: photos[index].small) { $0.resizable().aspectRatio(contentMode: .fit) } placeholder: { ProgressView() }
                }
                .id(index)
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
        .environment(\.colorScheme, .dark)
        .foregroundStyle(.white)
        .accessibilityAddTraits(.isModal)
    }
}
