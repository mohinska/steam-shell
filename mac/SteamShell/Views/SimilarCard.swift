import SwiftUI

/// Games like the one that is open. Asks only when the page is looked at; without an answer there is no card.
struct SimilarCard: View {
    let model: AppModel
    let gameId: Int

    var body: some View {
        let games = model.similar[gameId]
        if games?.isEmpty != true {
            VStack(alignment: .leading, spacing: Look.gap) {
                HStack(spacing: 10) {
                    Text("Similar games").font(.cardTitle)
                    if games == nil { DotSpinner() }
                    Spacer()
                }
                .frame(minHeight: 30)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: Look.gap, alignment: .top), count: 4), spacing: Look.gap) {
                    ForEach(games ?? []) { hit in
                        Card(title: hit.name, urls: model.headers(of: hit), seed: hit.id, shape: 460.0 / 215, chosen: false) {
                            model.open(from: hit, among: games ?? [])
                        } note: {
                            StoreNote(model: model, hit: hit)
                        }
                    }
                }
                .padding(.horizontal, -Look.ring)
            }
            .card()
            .task(id: gameId) { await model.findSimilar(to: gameId) }
        }
    }
}

/// Price, discount, and whether the game is wished and runs on a Mac.
struct StoreNote: View {
    let model: AppModel
    let hit: StoreHit
    /// at the right end of a line, with the price last, so that the prices stand one below the other
    var atEnd = false

    var body: some View {
        HStack(spacing: 6) {
            if atEnd {
                signs
                discount
                price
            } else {
                price
                discount
                Spacer(minLength: 0)
                signs
            }
        }
        .monospacedDigit()
    }

    private var price: some View { Text(Format.price(hit.price)) }

    @ViewBuilder private var discount: some View {
        if Format.discount(hit.price) > 0 { Text("−\(Format.discount(hit.price))%").fontWeight(.semibold).foregroundStyle(.primary) }
    }

    @ViewBuilder private var signs: some View {
        if model.wishes(hit.id) { Image(systemName: "heart.fill").accessibilityLabel("In the wishlist") }
        if hit.mac { Image(systemName: "apple.logo").accessibilityLabel("Runs on Mac") }
    }
}
