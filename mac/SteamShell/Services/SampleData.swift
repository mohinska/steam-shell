import Foundation

/// A made-up library: to look around before there is a key, and for the tests (launch argument `-sample-data`).
enum SampleData {
    static let asked = ProcessInfo.processInfo.arguments.contains("-sample-data")
    static let profile = Profile(id: "0", name: "Sample player", avatar: nil)

    private static let library: [(String, Int, Int, Int, Double)] = [
        ("Night Mail", 2480, 18, 31, 1), ("Depth 400", 725, 9, 24, 3), ("Garden of Errors", 4068, 40, 42, 7),
        ("Last Lighthouse", 510, 5, 20, 9), ("Slow Train North", 1395, 14, 28, 40), ("Moth Season", 350, 7, 16, 70),
        ("Spare Key", 190, 12, 12, 140), ("Low Moon", 40, 1, 35, 200),
    ]

    private static let names: [(String, String)] = [
        ("First Steps", "Finish the opening chapter"), ("Early Riser", "Start a day before sunrise"),
        ("Collector", "Find ten hidden items"), ("No Map Needed", "Reach the exit without the map"),
        ("Patient", "Wait a full minute without moving"), ("Good Listener", "Hear every conversation"),
        ("Quick Hands", "Finish a level in two minutes"), ("Untouched", "Clear a chapter without damage"),
        ("Long Way Round", "Visit every location"), ("Second Look", "Finish the game twice"),
        ("Night Owl", "Play one full night in game"), ("Everything", "Unlock all other achievements"),
    ]

    static let macGames = [
        MacGame(path: "/sample/Paper Boats.app", name: "Paper Boats", bundle: "sample.boats", version: "1.2", kind: "Puzzle", fromAppStore: true),
        MacGame(path: "/sample/Quiet Hills.app", name: "Quiet Hills", bundle: "sample.hills", version: "3.0", kind: "Adventure", fromAppStore: false),
    ]

    static func games(now: Date = .now) -> [Game] {
        library.enumerated().map { index, item in
            Game(id: index + 8, name: item.0, minutes: item.1, lastPlayed: now.addingTimeInterval(-item.4 * 86400), icon: nil)
        }
    }

    static func achievements(now: Date = .now) -> [Int: AchievementSet] {
        var sets: [Int: AchievementSet] = [:]
        for (index, item) in library.enumerated() {
            let items = (0..<item.3).map { n -> Achievement in
                let (name, detail) = names[n % names.count]
                let round = n / names.count
                return Achievement(id: "\(n)", name: round == 0 ? name : "\(name) \(round + 1)", detail: detail, done: n < item.2,
                                   unlocked: n < item.2 ? now.addingTimeInterval(Double(n - item.2) * 90000) : nil,
                                   share: 90 / (1 + Double(n) * 0.35))
            }
            sets[index + 8] = AchievementSet(items: items, fetched: now, complete: true)
        }
        return sets
    }

    static let requirements = Requirements(systems: ["macOS", "Windows"].map { name in
        Requirements.System(name: name,
                            minimum: [.init(name: "OS", value: name == "macOS" ? "macOS 12" : "Windows 10"), .init(name: "Memory", value: "4 GB RAM"),
                                      .init(name: "Storage", value: "2 GB available space")],
                            recommended: [.init(name: "OS", value: name == "macOS" ? "macOS 14" : "Windows 11"), .init(name: "Memory", value: "8 GB RAM")])
    })

    static let pages: [StorePage] = [
        page(23, "Moon Post", 24900, "Deliver letters across a quiet moon, one crater at a time.", "Adventure", 22),
        page(21, "Moth and Lamp", 18000, "A short puzzle game about finding light without touching it.", "Puzzle", 14),
        page(19, "Signal Keeper", 32000, "Keep the coast lit through forty stormy nights.", "Strategy", 30),
        page(20, "Night Freight", 41000, "Run a cargo line that only moves after dark.", "Simulation", 38),
    ]

    static let studio = Studio(about: "Three people and a kettle. We make small games for long evenings.",
                               links: [GameLink("https://example.com", name: "Website")].compactMap { $0 }, games: pages.map(hit), total: pages.count, complete: true)

    static let reviews = Reviews(summary: .init(verdict: "Very Positive", positive: 1840, total: 2000), list: [
        .init(id: "1", text: "Quiet, strange and over too soon. I went back the same evening.", up: true, played: 640, date: .now.addingTimeInterval(-86400 * 9), helped: 128),
        .init(id: "2", text: "The second half asks for a lot of patience.", up: false, played: 190, date: .now.addingTimeInterval(-86400 * 40), helped: 31),
    ])

    static let wishlist = [hit(pages[0]), hit(pages[1])]

    private static func hit(_ page: StorePage) -> StoreHit {
        StoreHit(id: page.id, name: page.name, price: page.price, image: nil, mac: page.platforms.mac)
    }

    static func page(of game: Game) -> StorePage { page(game.id, game.name, 0, "", "Adventure", 0) }

    static let discoveries = [
        Discover.Found(hit: hit(pages[2]), because: ["Moon Post", "Moth and Lamp"]),
        Discover.Found(hit: StoreHit(id: 20, name: "Night Freight", price: pages[3].price, image: nil, mac: false), because: ["Moon Post"]),
    ]

    static func hits(_ query: String) -> [StoreHit] {
        pages.filter { Search.rank($0.name, query) != nil }
            .map(hit)
    }

    private static func page(_ id: Int, _ name: String, _ price: Int, _ about: String, _ genre: String, _ achievements: Int) -> StorePage {
        StorePage(id: id, name: name, about: about, price: Price(currency: "UAH", initial: price, final: price), free: false,
                  platforms: Platforms(mac: true, windows: true), requirements: requirements, genres: [genre], developers: ["Sample Studio"], publishers: ["Sample Studio"], released: "1 Dec, 2026", achievements: achievements, header: nil, photos: [], links: [GameLink("https://example.com", name: "Website")].compactMap { $0 },
                  modes: ["Single-player", "Online Co-op"], controller: "Full support",
                  languages: [Language(name: "English", voiced: true), Language(name: "Ukrainian", voiced: false)], dlcIds: [],
                  dlc: [StoreHit(id: id + 1000, name: name + ": Soundtrack", price: Price(currency: "UAH", initial: 9900, final: 9900), image: nil, mac: true)])
    }
}
