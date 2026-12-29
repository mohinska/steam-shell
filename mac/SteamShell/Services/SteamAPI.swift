import Foundation

enum APIError: Error, Equatable {
    case http(Int)
    /// the key is wrong or was revoked
    case badKey
    /// Steam does not show the games of this account to the key
    case hidden
    case unreadable
    /// changing the wishlist needs a sign-in
    case signedOut
}

/// The official Steam Web API. Needs the key of the owner; it is sent only to api.steampowered.com.
struct SteamAPI: Sendable {
    private static let base = URL(string: "https://api.steampowered.com")!
    let key: String
    let steamId: String

    func games() async throws -> [Game] {
        try Self.readGames(await get("IPlayerService/GetOwnedGames/v1", [
            "steamid": steamId, "include_appinfo": "1", "include_played_free_games": "1",
            "skip_unvetted_apps": "false", // or games that Steam still calls "limited" are left out
        ]))
    }

    func profile() async throws -> Profile {
        try Self.readProfile(await get("ISteamUser/GetPlayerSummaries/v2", ["steamids": steamId]))
    }

    /// Names and what is unlocked: one request, enough for the counts in the list.
    func achievements(_ game: Int) async throws -> AchievementSet {
        do {
            let data = try await get("ISteamUserStats/GetPlayerAchievements/v1", [
                "steamid": steamId, "appid": "\(game)", "l": "english",
            ])
            return try Self.readAchievements(data)
        } catch APIError.http(400) { // the game has no achievements
            return AchievementSet(items: [], fetched: .now, complete: true)
        }
    }

    /// The same with pictures, and how many players have each one.
    func allAboutAchievements(_ game: Int) async throws -> AchievementSet {
        var set = try await achievements(game)
        guard !set.items.isEmpty else { return set }
        async let schema = try? get("ISteamUserStats/GetSchemaForGame/v2", ["appid": "\(game)", "l": "english"])
        async let shares = try? get("ISteamUserStats/GetGlobalAchievementPercentagesForApp/v2", ["gameid": "\(game)"])
        let (schemaData, shareData) = await (schema, shares)
        set.complete = schemaData != nil && shareData != nil
        if let schemaData { Self.addSchema(schemaData, to: &set) }
        if let shareData { Self.addShares(shareData, to: &set) }
        return set
    }

    /// "https://steamcommunity.com/id/name" has only a name; Steam knows the number behind it.
    static func resolve(name: String, key: String) async throws -> String {
        let data = try await SteamAPI(key: key, steamId: "").get("ISteamUser/ResolveVanityURL/v1", ["vanityurl": name])
        struct Answer: Decodable { struct Body: Decodable { let steamid: String? }; let response: Body }
        guard let id = try JSONDecoder().decode(Answer.self, from: data).response.steamid else { throw APIError.hidden }
        return id
    }

    private func get(_ path: String, _ query: [String: String]) async throws -> Data {
        var url = Self.base.appending(path: path + "/")
        url.append(queryItems: [URLQueryItem(name: "key", value: key)] + query.map { URLQueryItem(name: $0.key, value: $0.value) })
        do {
            return try await Web.data(url)
        } catch APIError.http(let status) where status == 401 {
            throw APIError.badKey
        } catch APIError.http(let status) where status == 403 {
            // the same answer means a wrong key, or achievements that are not public
            throw path.contains("GetPlayerAchievements") ? APIError.hidden : APIError.badKey
        }
    }

    // MARK: reading the answers

    static func readGames(_ data: Data) throws -> [Game] {
        struct Answer: Decodable {
            struct Body: Decodable { let games: [Item]? }
            struct Item: Decodable {
                let appid: Int, name: String?, playtime_forever: Int?, img_icon_url: String?, rtime_last_played: Double?
            }
            let response: Body
        }
        guard let games = try JSONDecoder().decode(Answer.self, from: data).response.games else { throw APIError.hidden }
        return games.map { item in
            let played = item.rtime_last_played ?? 0
            return Game(id: item.appid, name: item.name ?? "App \(item.appid)", minutes: item.playtime_forever ?? 0,
                        lastPlayed: played > 100_000 ? Date(timeIntervalSince1970: played) : nil, icon: item.img_icon_url)
        }
        .sorted(by: recentFirst)
    }

    static func recentFirst(_ a: Game, _ b: Game) -> Bool {
        let first = a.lastPlayed ?? .distantPast, second = b.lastPlayed ?? .distantPast
        return first == second ? a.name.localizedStandardCompare(b.name) == .orderedAscending : first > second
    }

    static func readProfile(_ data: Data) throws -> Profile {
        struct Answer: Decodable {
            struct Body: Decodable { let players: [Item] }
            struct Item: Decodable { let steamid: String, personaname: String, avatarfull: String? }
            let response: Body
        }
        guard let item = try JSONDecoder().decode(Answer.self, from: data).response.players.first else { throw APIError.hidden }
        return Profile(id: item.steamid, name: item.personaname, avatar: item.avatarfull.flatMap(URL.init(string:)))
    }

    static func readAchievements(_ data: Data, now: Date = .now) throws -> AchievementSet {
        struct Answer: Decodable {
            struct Body: Decodable { let success: Bool?, achievements: [Item]? }
            struct Item: Decodable { let apiname: String, achieved: Int, unlocktime: Double?, name: String?, description: String? }
            let playerstats: Body
        }
        let items = try JSONDecoder().decode(Answer.self, from: data).playerstats.achievements ?? []
        return AchievementSet(items: items.map { item in
            let time = item.unlocktime ?? 0
            return Achievement(id: item.apiname, name: item.name.flatMap { $0.isEmpty ? nil : $0 } ?? item.apiname,
                               detail: item.description ?? "", done: item.achieved == 1,
                               unlocked: item.achieved == 1 && time > 0 ? Date(timeIntervalSince1970: time) : nil)
        }, fetched: now, complete: items.isEmpty)
    }

    static func addSchema(_ data: Data, to set: inout AchievementSet) {
        struct Answer: Decodable {
            struct Body: Decodable { let availableGameStats: Stats? }
            struct Stats: Decodable { let achievements: [Item]? }
            struct Item: Decodable { let name: String, displayName: String?, description: String?, icon: String?, icongray: String? }
            let game: Body
        }
        guard let items = try? JSONDecoder().decode(Answer.self, from: data).game.availableGameStats?.achievements else { return }
        let known = Dictionary(items.map { ($0.name, $0) }, uniquingKeysWith: { first, _ in first })
        for index in set.items.indices {
            guard let item = known[set.items[index].id] else { continue }
            if let name = item.displayName, !name.isEmpty { set.items[index].name = name }
            if set.items[index].detail.isEmpty { set.items[index].detail = item.description ?? "" }
            set.items[index].icon = item.icon.flatMap(URL.init(string:))
            set.items[index].iconLocked = item.icongray.flatMap(URL.init(string:))
        }
    }

    static func addShares(_ data: Data, to set: inout AchievementSet) {
        struct Answer: Decodable {
            struct Body: Decodable { let achievements: [Item] }
            struct Item: Decodable {
                let name: String, percent: Double
                enum CodingKeys: CodingKey { case name, percent }
                // Steam has sent the percent both as a number and as a text
                init(from decoder: Decoder) throws {
                    let box = try decoder.container(keyedBy: CodingKeys.self)
                    name = try box.decode(String.self, forKey: .name)
                    if let number = try? box.decode(Double.self, forKey: .percent) {
                        percent = number
                    } else {
                        percent = Double(try box.decode(String.self, forKey: .percent)) ?? 0
                    }
                }
            }
            let achievementpercentages: Body
        }
        guard let items = try? JSONDecoder().decode(Answer.self, from: data).achievementpercentages.achievements else { return }
        let known = Dictionary(items.map { ($0.name, $0.percent) }, uniquingKeysWith: { first, _ in first })
        for index in set.items.indices { set.items[index].share = known[set.items[index].id] }
    }
}

/// Plain requests. Errors never carry the address, because it holds the key.
enum Web {
    private static let session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 15
        config.httpShouldSetCookies = false // only the requests that need a cookie carry one
        return URLSession(configuration: config)
    }()

    static func data(_ url: URL) async throws -> Data { try await data(URLRequest(url: url)) }

    static func data(_ request: URLRequest) async throws -> Data {
        let (data, response) = try await session.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(status) else { throw APIError.http(status) }
        return data
    }
}
