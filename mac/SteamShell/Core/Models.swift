import Foundation

/// A game in the library of the owner.
struct Game: Codable, Identifiable, Hashable, Sendable {
    let id: Int
    let name: String
    let minutes: Int
    let lastPlayed: Date?
    /// hash of the small icon; nil for games without one
    let icon: String?

    var iconURL: URL? {
        guard let icon, !icon.isEmpty else { return nil }
        return URL(string: "https://media.steampowered.com/steamcommunity/public/images/apps/\(id)/\(icon).jpg")
    }
}

struct Achievement: Codable, Identifiable, Hashable, Sendable {
    let id: String
    var name: String
    var detail: String
    var done: Bool
    var unlocked: Date?
    /// percent of players who have it
    var share: Double?
    var icon: URL?
    var iconLocked: URL?
}

/// All achievements of one game, as they were at `fetched`.
struct AchievementSet: Codable, Hashable, Sendable {
    var items: [Achievement]
    var fetched: Date
    /// pictures and shares are there too, not only names and what is unlocked
    var complete: Bool

    var total: Int { items.count }
    var doneCount: Int { items.lazy.filter(\.done).count }
    /// the last one unlocked
    var latest: Achievement? {
        items.filter(\.done).max { ($0.unlocked ?? .distantPast) < ($1.unlocked ?? .distantPast) }
    }
    /// what is left, the one most players have first
    var left: [Achievement] {
        items.filter { !$0.done }.sorted { ($0.share ?? -1) > ($1.share ?? -1) }
    }
    /// unlocked ones in the order they were unlocked, then what is left
    var ordered: [Achievement] {
        items.filter(\.done).sorted { ($0.unlocked ?? .distantPast) > ($1.unlocked ?? .distantPast) } + left
    }
}

struct Profile: Codable, Hashable, Sendable {
    let id: String
    let name: String
    let avatar: URL?
}

struct Price: Codable, Hashable, Sendable {
    let currency: String
    /// hundredths, as Steam sends them
    let initial: Int
    let final: Int
}

struct StoreHit: Codable, Identifiable, Hashable, Sendable {
    let id: Int
    let name: String
    let price: Price?
    let image: URL?
    let mac: Bool
}

/// The systems a game was made for.
struct Platforms: Codable, Hashable, Sendable {
    var mac = false
    var windows = false
    var linux = false

    var all: [(name: String, there: Bool)] { [("macOS", mac), ("Windows", windows), ("Linux", linux)] }
    var names: String { all.filter(\.there).map(\.name).joined(separator: ", ") }
}

/// A page of the game somewhere else: its site, YouTube, Discord.
struct GameLink: Codable, Hashable, Sendable {
    let name: String
    let url: URL

    private static let known = ["youtube.com": "YouTube", "youtu.be": "YouTube", "facebook.com": "Facebook", "twitter.com": "X", "x.com": "X",
                                "twitch.tv": "Twitch", "discord.gg": "Discord", "discord.com": "Discord", "reddit.com": "Reddit",
                                "instagram.com": "Instagram", "tiktok.com": "TikTok", "bsky.app": "Bluesky", "t.me": "Telegram", "vk.com": "VK", "weibo.com": "Weibo"]

    /// nil for anything that is not a web address
    init?(_ address: String, name: String? = nil) {
        guard let url = URL(string: address), url.scheme == "https" || url.scheme == "http", let host = url.host()?.lowercased() else { return nil }
        self.url = url
        self.name = name ?? Self.known.first { host == $0.key || host.hasSuffix("." + $0.key) }?.value
            ?? (host.hasPrefix("www.") ? String(host.dropFirst(4)) : host)
    }
}

struct StorePage: Codable, Hashable, Sendable {
    let id: Int
    let name: String
    let about: String
    let price: Price?
    let free: Bool
    let platforms: Platforms
    let requirements: Requirements
    let genres: [String]
    let developers: [String]
    let publishers: [String]
    let released: String
    let achievements: Int?
    let header: URL?
    let photos: [Photo]
    var links: [GameLink]
    let modes: [String]
    let controller: String
    let languages: [Language]
    let dlcIds: [Int]
    /// asked after the page itself
    var dlc: [StoreHit] = []
    /// the number of the demo, which Steam installs like a game
    var demo: Int?

    struct Photo: Codable, Hashable, Sendable { let small: URL, full: URL }
}
