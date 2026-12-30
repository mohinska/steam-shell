import Foundation

/// What players say about a game: the verdict over all languages, and a few reviews in English.
struct Reviews: Hashable, Sendable {
    struct Summary: Hashable, Sendable {
        /// "Very Positive", in the words of Steam
        let verdict: String
        let positive: Int
        let total: Int
        var share: Int { total > 0 ? Int((Double(positive) * 100 / Double(total)).rounded()) : 0 }
    }

    struct Review: Hashable, Identifiable, Sendable {
        let id: String
        let text: String
        let up: Bool
        /// minutes the author had played when it was written
        let played: Int
        let date: Date
        /// how many people found it helpful
        let helped: Int
    }

    var summary: Summary?
    var list: [Review] = []

    /// Reviews are written with BBCode. What is marked as a spoiler stays hidden.
    static func plain(_ text: String) -> String {
        let steps = [("\\[spoiler\\][\\s\\S]*?\\[/spoiler\\]", "(spoiler)"), ("\\[\\*\\]\\s*", "• "),
                     ("\\[/?(b|i|u|h1|h2|h3|hr|url|list|olist|quote|code|strike|table|tr|td|th|noparse|p)(=[^\\]]*)?\\]", ""),
                     ("[ \\t]+\\n", "\n"), ("\\n{3,}", "\n\n")]
        var out = text.replacingOccurrences(of: "\r", with: "")
        for (pattern, new) in steps { out = out.replacingOccurrences(of: pattern, with: new, options: [.regularExpression, .caseInsensitive]) }
        return out.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

/// The page of a studio in the store. For one that has not made a page Steam shows the list of its games.
enum Maker: String {
    case developer, publisher
    /// a studio that is followed: Steam does not say which of the two it is
    case followed

    func page(_ name: String) -> URL? {
        guard self != .followed, !name.isEmpty, let safe = name.addingPercentEncoding(withAllowedCharacters: .alphanumerics) else { return nil }
        return URL(string: "https://store.steampowered.com/\(rawValue)/\(safe)")
    }
}
