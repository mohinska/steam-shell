import Foundation

/// A language of a game; `voiced` when it is spoken too, not only written.
struct Language: Codable, Hashable, Sendable {
    let name: String
    let voiced: Bool

    /// "English<strong>*</strong>, Ukrainian<br><strong>*</strong>languages with full audio support"
    static func list(_ html: String) -> [Language] {
        let names = html.components(separatedBy: "<br").first ?? ""
        return Format.plain(names).split(separator: ",").compactMap { part in
            let name = part.trimmingCharacters(in: CharacterSet(charactersIn: "* \n\t"))
            return name.isEmpty ? nil : Language(name: name, voiced: part.contains("*"))
        }
    }
}

enum Features {
    /// Ways to play out of all categories of the store, without the general ones when a more exact one is there.
    static func modes(_ categories: [(id: Int, name: String)]) -> [String] {
        let known: Set<Int> = [1, 2, 9, 20, 24, 36, 37, 38, 39, 47, 48, 49]
        let ids = Set(categories.map(\.id))
        var general: Set<Int> = []
        if !ids.isDisjoint(with: [38, 39, 48]) { general.insert(9) } // co-op
        if !ids.isDisjoint(with: [36, 37, 47]) { general.insert(49) } // against each other
        if !ids.isDisjoint(with: [37, 39]) { general.insert(24) } // on one screen
        if !ids.isDisjoint(with: [9, 20, 36, 37, 38, 39, 47, 48, 49]) { general.insert(1) } // with others
        return categories.filter { known.contains($0.id) && !general.contains($0.id) }.map(\.name)
    }

    static func controller(_ categories: [(id: Int, name: String)], field: String?) -> String {
        let ids = Set(categories.map(\.id))
        if ids.contains(28) || field == "full" { return "Full support" }
        if ids.contains(18) || field == "partial" { return "Partial support" }
        return "Not listed"
    }
}
