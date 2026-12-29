import Foundation

/// System requirements as the store lists them. Steam sends them as HTML, one list for each system.
struct Requirements: Codable, Hashable, Sendable {
    struct Line: Codable, Hashable, Sendable { let name: String, value: String }
    struct System: Codable, Hashable, Sendable {
        let name: String
        let minimum: [Line]
        let recommended: [Line]
    }

    var systems: [System] = []

    /// "<strong>Minimum:</strong><br><ul><li><strong>OS:</strong> 10.15<br></li>..." -> OS: 10.15, ...
    static func lines(_ html: String) -> [Line] {
        let listed = html.contains("<li")
        let parts = html.replacingOccurrences(of: listed ? "<li[^>]*>" : "<br[^>]*>", with: "\u{1}", options: .regularExpression)
            .components(separatedBy: "\u{1}")
        return parts.dropFirst(listed ? 1 : 0).compactMap { part in
            var name = "", rest = part
            if let end = part.range(of: "</strong>") {
                name = clean(String(part[..<end.lowerBound])).trimmingCharacters(in: CharacterSet(charactersIn: ":* "))
                rest = String(part[end.upperBound...])
            }
            let value = clean(rest)
            // without a value it is only the heading "Minimum"
            return value.isEmpty ? nil : Line(name: name, value: value)
        }
    }

    private static func clean(_ html: String) -> String {
        Format.plain(html.replacingOccurrences(of: "<br[^>]*>", with: " ", options: .regularExpression))
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespaces)
    }
}
