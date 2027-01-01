import SwiftUI

/// The verdict of the players and a few of their reviews. Without an answer there is no card.
struct ReviewsCard: View {
    let model: AppModel
    let gameId: Int
    @State private var all = false
    @AppStorage("reviewsFolded") private var folded = false

    var body: some View {
        let reviews = model.reviews[gameId]
        VStack(spacing: 0) { // stays when there is nothing to show, so that the question is asked
            if let reviews, let summary = reviews.summary {
                VStack(alignment: .leading, spacing: Look.gap) {
                    HStack(spacing: 10) {
                        FoldTitle(title: "Reviews", count: Self.count(summary.total), folded: $folded)
                        if !folded, reviews.list.count > 3 { SmallButton(title: all ? "Show less" : "Show more") { all.toggle() } }
                    }
                    .frame(minHeight: 30)
                    verdict(summary) // stays when the card is folded
                    if !folded, !reviews.list.isEmpty {
                        VStack(alignment: .leading, spacing: 0) {
                            ForEach(all ? reviews.list : Array(reviews.list.prefix(3))) { review in
                                Divider()
                                ReviewLine(review: review)
                            }
                        }
                    }
                    if !folded, let url = URL(string: "https://steamcommunity.com/app/\(gameId)/reviews/") { LinkButton(title: "All reviews on Steam", url: url) }
                }
                .card()
                .springy(all)
                .springy(folded)
            }
        }
        .task(id: gameId) { await model.findReviews(of: gameId) }
    }

    /// twenty dots, as many filled as twentieths of the players like it
    private func verdict(_ summary: Reviews.Summary) -> some View {
        HStack(spacing: 18) {
            DotNumber(text: "\(summary.share)", dot: 5, label: "Percent of players who like it")
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 5) {
                    ForEach(0..<20, id: \.self) { index in
                        Rectangle().fill(.primary.opacity(index < Int((Double(summary.share) / 5).rounded()) ? 0.9 : 0.15)).frame(width: 9, height: 9)
                    }
                }
                .accessibilityHidden(true)
                Text(summary.verdict + ", \(summary.share)% like it").font(.system(size: 13)).foregroundStyle(.secondary)
            }
        }
    }

    static func count(_ number: Int) -> String { number.formatted(.number.locale(Locale(identifier: "en_US"))) }
}

/// One review; a long one is folded.
private struct ReviewLine: View {
    let review: Reviews.Review
    @State private var open = false
    private var long: Bool { review.text.count > 320 || review.text.split(separator: "\n", omittingEmptySubsequences: false).count > 5 }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: review.up ? "hand.thumbsup.fill" : "hand.thumbsdown.fill").accessibilityHidden(true)
                Text(review.up ? "Recommended" : "Not recommended").fontWeight(.semibold)
                Spacer(minLength: 8)
                Text("\(review.played / 60) h played, " + Format.day(review.date)).font(.small).foregroundStyle(.secondary).monospacedDigit()
            }
            Text(review.text)
                .lineSpacing(3)
                .lineLimit(long && !open ? 5 : nil)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
            HStack(spacing: 12) {
                if long {
                    Button(open ? "Show less" : "Read more") { open.toggle() }.buttonStyle(PressStyle()).fontWeight(.semibold)
                }
                if review.helped > 0 { Text("\(ReviewsCard.count(review.helped)) found it helpful").foregroundStyle(.secondary) }
            }
            .font(.small)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, Look.gap)
        .springy(open)
    }
}

/// The verdict in one line, for the top of a page.
struct RatingNote: View {
    let summary: Reviews.Summary?

    var body: some View {
        if let summary {
            HStack(spacing: 5) {
                Image(systemName: summary.share >= 40 ? "hand.thumbsup.fill" : "hand.thumbsdown.fill").font(.system(size: 12))
                Text("\(summary.share)%").fontWeight(.semibold).monospacedDigit()
            }
            .help("\(summary.verdict), \(ReviewsCard.count(summary.total)) reviews")
            .accessibilityElement()
            .accessibilityLabel("\(summary.share)% of players like it")
        }
    }
}
