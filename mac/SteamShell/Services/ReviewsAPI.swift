import Foundation

/// Reviews of players, from the Web API. It works without a key, and none is sent.
struct ReviewsAPI: Sendable {
    func reviews(of id: Int) async throws -> Reviews {
        // the numbers count only the languages that were asked for, so they need a question of their own
        async let all = ask(id, ["languages": ["all"], "num_per_page": 1])
        async let some = ask(id, ["languages": ["english"], "num_per_page": 10, "day_range": 365])
        var reviews = try Self.read(await all)
        reviews.list = (try? Self.read(await some).list) ?? []
        return reviews
    }

    private func ask(_ id: Int, _ more: [String: Any]) async throws -> Data {
        let ask = more.merging(["appid": id, "purchase_type": 1]) { first, _ in first }
        let text = String(decoding: try JSONSerialization.data(withJSONObject: ask), as: UTF8.self)
        var url = URL(string: "https://api.steampowered.com/IUserReviewsService/GetAppReviews/v1/")!
        url.append(queryItems: [URLQueryItem(name: "input_json", value: text)])
        return try await Web.data(url)
    }

    static func read(_ data: Data) throws -> Reviews {
        /// Steam writes big numbers as text
        struct Text: Decodable {
            let value: String
            init(from decoder: Decoder) throws {
                let box = try decoder.singleValueContainer()
                if let text = try? box.decode(String.self) { value = text } else { value = String(try box.decode(UInt64.self)) }
            }
        }
        struct Answer: Decodable {
            struct Body: Decodable { let query_summary: Summary?, reviews: [Entry]? }
            struct Summary: Decodable { let review_score_desc: String?, total_positive: Int?, total_reviews: Int? }
            struct Author: Decodable { let playtime_at_review: Int?, playtime_forever: Int? }
            struct Entry: Decodable {
                let recommendationid: Text, author: Author?, review: String?, voted_up: Bool?, votes_up: Int?, timestamp_created: Double?
            }
            let response: Body
        }
        let body = try JSONDecoder().decode(Answer.self, from: data).response
        var reviews = Reviews()
        if let summary = body.query_summary, let total = summary.total_reviews, total > 0 {
            reviews.summary = Reviews.Summary(verdict: summary.review_score_desc ?? "", positive: summary.total_positive ?? 0, total: total)
        }
        reviews.list = (body.reviews ?? []).compactMap { entry in
            let text = Reviews.plain(entry.review ?? "")
            guard !text.isEmpty else { return nil }
            return Reviews.Review(id: entry.recommendationid.value, text: text, up: entry.voted_up ?? false,
                                  played: entry.author?.playtime_at_review ?? entry.author?.playtime_forever ?? 0,
                                  date: Date(timeIntervalSince1970: entry.timestamp_created ?? 0), helped: entry.votes_up ?? 0)
        }
        return reviews
    }
}
