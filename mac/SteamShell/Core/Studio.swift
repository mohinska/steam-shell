import Foundation

/// Who makes or publishes games: what the studio says about itself, its links and its games.
struct Studio: Hashable, Sendable {
    struct Key: Hashable, Sendable { let kind: Maker, name: String }

    /// what the page was read as, when the key does not say it
    var kind: Maker?
    var about = ""
    var picture: URL?
    var links: [GameLink] = []
    var games: [StoreHit] = []
    /// how many Steam says there are
    var total = 0
    /// all games are here
    var complete = false

    /// Read from the page of the studio in the store, which is meant for people. nil when the studio has not made one:
    /// then Steam shows its search instead.
    static func read(_ html: String) -> Studio? {
        guard let title = meta("og:title", in: html), title.hasPrefix("Steam Developer") || title.hasPrefix("Steam Publisher") else { return nil }
        // the links of Steam itself are in the footer
        let own = html.range(of: "id=\"footer\"").map { String(html[..<$0.lowerBound]) } ?? html
        var links: [GameLink] = []
        for address in all("<a\\s[^>]*href=\"([^\"]+)\"", in: own) {
            guard let url = target(Format.plain(address)), let host = url.host()?.lowercased(),
                  !["steampowered.com", "steamcommunity.com", "steamstatic.com", "steamgames.com", "valve.net"].contains(where: { host == $0 || host.hasSuffix("." + $0) }),
                  let link = GameLink(url.absoluteString), !links.contains(where: { $0.url == link.url }) else { continue }
            links.append(link)
        }
        return Studio(about: Format.plain(meta("og:description", in: html) ?? "").trimmingCharacters(in: .whitespacesAndNewlines),
                      picture: meta("og:image", in: html).flatMap(URL.init(string:)), links: Array(links.prefix(8)))
    }

    /// Steam leads through a page that warns about foreign sites; the address behind it is a part of its own.
    private static func target(_ address: String) -> URL? {
        guard let url = URL(string: address) else { return nil }
        guard url.path().contains("linkfilter") else { return url }
        let parts = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        return parts.first { $0.name == "u" || $0.name == "url" }?.value.flatMap(URL.init(string:))
    }

    private static func meta(_ name: String, in html: String) -> String? {
        all("<meta[^>]*property=\"\(name)\"[^>]*content=\"([^\"]*)\"", in: html).first
    }

    private static func all(_ pattern: String, in html: String) -> [String] {
        guard let search = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive) else { return [] }
        return search.matches(in: html, range: NSRange(html.startIndex..., in: html)).compactMap { match in
            Range(match.range(at: 1), in: html).map { String(html[$0]) }
        }
    }
}

/// A studio that the person follows on Steam. Steam gives only its number, the name is that of its group.
struct Followed: Codable, Hashable, Identifiable, Sendable {
    let id: Int
    let name: String
    let picture: URL?

    static func address(_ id: Int) -> URL { URL(string: "https://steamcommunity.com/gid/\(103_582_791_429_521_408 + id)/memberslistxml/?xml=1")! }

    static func read(_ xml: String, id: Int) -> Followed? {
        func value(_ tag: String) -> String? {
            guard let start = xml.range(of: "<\(tag)>"), let end = xml.range(of: "</\(tag)>", range: start.upperBound..<xml.endIndex) else { return nil }
            return String(xml[start.upperBound..<end.lowerBound]).replacingOccurrences(of: "<![CDATA[", with: "").replacingOccurrences(of: "]]>", with: "")
                .trimmingCharacters(in: .whitespacesAndNewlines)
        }
        guard let name = value("groupName"), !name.isEmpty else { return nil }
        return Followed(id: id, name: name, picture: value("avatarFull").flatMap(URL.init(string:)))
    }
}
