import Foundation

/// Search and pages of the store. Steam does not document these addresses, so everything here may fail
/// and the app must stay useful without it. No key and no account is sent.
struct StoreAPI: Sendable {
    private static let base = URL(string: "https://store.steampowered.com/api")!
    /// two letters, sets the prices
    let region: String

    func search(_ text: String) async throws -> [StoreHit] {
        try Self.readHits(await get("storesearch", ["term": text]))
    }

    /// `search` is quick but knows only the first few; this is the search page of the store, up to fifty games.
    func searchAll(_ text: String) async throws -> [Int] {
        var url = URL(string: "https://store.steampowered.com/search/results/")!
        let query = ["term": text, "start": "0", "count": "50", "infinite": "1", "category1": "998", "l": "english", "cc": region]
        url.append(queryItems: query.map { URLQueryItem(name: $0.key, value: $0.value) })
        return try Self.readAll(await Web.data(url))
    }

    static func readAll(_ data: Data) throws -> [Int] {
        struct Answer: Decodable { let results_html: String }
        return Discover.ids(in: try JSONDecoder().decode(Answer.self, from: data).results_html, without: 0)
    }

    func page(_ id: Int) async throws -> StorePage {
        try Self.readPage(await get("appdetails", ["appids": "\(id)"]), id: id)
    }

    /// The page "Similar items" of a game. It is meant for people, so only the numbers of the games are read from it.
    /// The first 18 are the similar ones; new releases and top sellers follow.
    func similar(_ id: Int) async throws -> [Int] {
        var url = URL(string: "https://store.steampowered.com/recommended/morelike/app/\(id)/")!
        url.append(queryItems: [URLQueryItem(name: "l", value: "english"), URLQueryItem(name: "cc", value: region)])
        return Array(Discover.ids(in: String(decoding: try await Web.data(url), as: UTF8.self), without: id).prefix(18))
    }

    private func get(_ path: String, _ query: [String: String]) async throws -> Data {
        var url = Self.base.appending(path: path + "/")
        url.append(queryItems: (query.merging(["l": "english", "cc": region]) { first, _ in first })
            .map { URLQueryItem(name: $0.key, value: $0.value) })
        return try await Web.data(url)
    }

    static func readHits(_ data: Data) throws -> [StoreHit] {
        struct Answer: Decodable {
            struct Item: Decodable {
                let id: Int, name: String, price: Price?, tiny_image: String?, platforms: [String: Bool]?
            }
            let items: [Item]
        }
        return try JSONDecoder().decode(Answer.self, from: data).items.map {
            StoreHit(id: $0.id, name: $0.name, price: $0.price, image: $0.tiny_image.flatMap(URL.init(string:)),
                     mac: $0.platforms?["mac"] ?? false)
        }
    }

    static func readPage(_ data: Data, id: Int) throws -> StorePage {
        struct Entry: Decodable { let success: Bool, data: Body? }
        struct Body: Decodable {
            struct Genre: Decodable { let description: String }
            struct Shot: Decodable { let path_thumbnail: String, path_full: String? }
            struct Release: Decodable { let date: String }
            struct Count: Decodable { let total: Int? }
            /// an empty list instead of an object when there is nothing to say
            struct Needs: Decodable {
                var minimum = "", recommended = ""
                enum CodingKeys: CodingKey { case minimum, recommended }
                init(from decoder: Decoder) throws {
                    guard let box = try? decoder.container(keyedBy: CodingKeys.self) else { return }
                    minimum = (try? box.decode(String.self, forKey: .minimum)) ?? ""
                    recommended = (try? box.decode(String.self, forKey: .recommended)) ?? ""
                }
            }
            let name: String
            let short_description: String?, header_image: String?, is_free: Bool?, price_overview: Price?
            let platforms: [String: Bool]?, genres: [Genre]?, screenshots: [Shot]?, release_date: Release?, achievements: Count?
            struct Category: Decodable { let id: Int, description: String }
            let categories: [Category]?, controller_support: String?, supported_languages: String?, dlc: [Int]?
            let website: String?, developers: [String]?, publishers: [String]?
            let mac_requirements: Needs?, pc_requirements: Needs?, linux_requirements: Needs?
        }
        guard let body = try JSONDecoder().decode([String: Entry].self, from: data)["\(id)"]?.data else { throw APIError.unreadable }
        let platforms = Platforms(mac: body.platforms?["mac"] ?? false, windows: body.platforms?["windows"] ?? false,
                                  linux: body.platforms?["linux"] ?? false)
        // Steam lists requirements also for systems the game was never made for
        let needs = [("macOS", platforms.mac, body.mac_requirements), ("Windows", platforms.windows, body.pc_requirements),
                     ("Linux", platforms.linux, body.linux_requirements)]
        let systems = needs.compactMap { name, there, needs -> Requirements.System? in
            guard there, let needs else { return nil }
            let system = Requirements.System(name: name, minimum: Requirements.lines(needs.minimum), recommended: Requirements.lines(needs.recommended))
            return system.minimum.isEmpty && system.recommended.isEmpty ? nil : system
        }
        let categories = (body.categories ?? []).map { (id: $0.id, name: $0.description) }
        return StorePage(
            id: id, name: body.name, about: Format.plain(body.short_description ?? ""), price: body.price_overview,
            free: body.is_free ?? false,
            platforms: platforms, requirements: Requirements(systems: systems),
            genres: (body.genres ?? []).map(\.description),
            developers: body.developers ?? [], publishers: body.publishers ?? [], released: body.release_date?.date ?? "",
            achievements: body.achievements?.total, header: body.header_image.flatMap(URL.init(string:)),
            photos: (body.screenshots ?? []).compactMap { shot in
                URL(string: shot.path_thumbnail).map { StorePage.Photo(small: $0, full: shot.path_full.flatMap(URL.init(string:)) ?? $0) }
            },
            links: [body.website.flatMap { GameLink($0, name: "Website") }].compactMap { $0 },
            modes: Features.modes(categories), controller: Features.controller(categories, field: body.controller_support),
            languages: Language.list(body.supported_languages ?? ""), dlcIds: body.dlc ?? [])
    }
}
