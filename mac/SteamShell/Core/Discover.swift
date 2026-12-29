import Foundation

/// Finds games like those that are saved. Steam names similar games for each of them; what is similar to several
/// saved games comes first, and what Steam names first counts more.
enum Discover {
    struct Seed: Hashable, Sendable { let id: Int, name: String }

    /// One found game and the saved games it is like.
    struct Match: Codable, Hashable, Sendable { let id: Int, because: [String] }

    struct Found: Codable, Hashable, Identifiable, Sendable {
        let hit: StoreHit
        let because: [String]
        var id: Int { hit.id }
        var reason: String { "Like " + because.prefix(2).joined(separator: ", ") }
    }

    /// The found games, best first, and those already shown. Every look takes the next ones.
    struct Deck: Codable, Sendable {
        var pool: [Match] = []
        var seen: Set<Int> = []
        /// which dozen of the wishlist it goes by
        var turn = 0

        /// nil when hardly anything new is left, unless a few will do
        mutating func deal(_ count: Int = 40, without known: Set<Int>, fewWillDo: Bool = false) -> [Match]? {
            let new = pool.filter { !seen.contains($0.id) && !known.contains($0.id) }.prefix(count)
            guard new.count >= (fewWillDo ? 1 : 8) else { return nil }
            seen.formUnion(new.map(\.id))
            return Array(new)
        }
    }

    /// Twelve games of the wishlist, others on every turn; while it is short, the most played games help.
    static func seeds(wishlist: [StoreHit], games: [Game], turn: Int = 0) -> [Seed] {
        let dozens = max((wishlist.count + 11) / 12, 1)
        let saved = wishlist.dropFirst(turn % dozens * 12).prefix(12).map { Seed(id: $0.id, name: $0.name) }
        guard wishlist.count < 4 else { return saved }
        let known = Set(saved.map(\.id))
        let played = games.filter { $0.minutes > 60 && !known.contains($0.id) }.sorted { $0.minutes > $1.minutes }
        return saved + played.prefix(4).map { Seed(id: $0.id, name: $0.name) }
    }

    static func rank(_ similar: [(seed: Seed, ids: [Int])], without known: Set<Int>) -> [Match] {
        var scores: [Int: Double] = [:], because: [Int: [(name: String, points: Double)]] = [:], order: [Int: Int] = [:]
        for (seed, ids) in similar {
            for (place, id) in ids.enumerated() where !known.contains(id) {
                let points = 1 / (1 + Double(place) * 0.08)
                scores[id, default: 0] += points
                because[id, default: []].append((seed.name, points))
                if order[id] == nil { order[id] = order.count }
            }
        }
        return scores.keys
            .sorted { scores[$0]! == scores[$1]! ? order[$0]! < order[$1]! : scores[$0]! > scores[$1]! }
            .map { id in Match(id: id, because: because[id]!.sorted { $0.points > $1.points }.map(\.name)) }
    }

    /// The numbers of the games on a page of the store, in their order, each once.
    static func ids(in html: String, without own: Int) -> [Int] {
        func all(_ pattern: String) -> [Int] {
            guard let search = try? NSRegularExpression(pattern: pattern) else { return [] }
            var seen: Set<Int> = [own]
            return search.matches(in: html, range: NSRange(html.startIndex..., in: html)).compactMap { match in
                Range(match.range(at: 1), in: html).flatMap { Int(html[$0]) }
            }.filter { seen.insert($0).inserted }
        }
        let marked = all("data-ds-appid=\"([0-9]+)\"")
        return marked.isEmpty ? all("store\\.steampowered\\.com/app/([0-9]+)") : marked
    }
}
