import Foundation

enum Search {
    /// How well a name answers a query: 0 is best, nil is no match.
    /// The start of the name, then the start of a word, then the first letters ("nms"), then anywhere.
    static func rank(_ name: String, _ query: String) -> Int? {
        let name = fold(name), query = fold(query)
        if query.isEmpty || name.hasPrefix(query) { return 0 }
        let words = name.split { !$0.isLetter && !$0.isNumber }
        if words.contains(where: { $0.hasPrefix(query) }) { return 1 }
        if query.count > 1, String(words.compactMap(\.first)).hasPrefix(query) { return 2 }
        return name.contains(query) ? 3 : nil
    }

    static func games(_ games: [Game], _ query: String) -> [Game] {
        games.enumerated()
            .compactMap { index, game in rank(game.name, query).map { (game, $0, index) } }
            .sorted { ($0.1, $0.2) < ($1.1, $1.2) }
            .map(\.0)
    }

    private static func fold(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespaces)
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "en_US"))
    }
}
