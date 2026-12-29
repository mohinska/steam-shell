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

    func page(_ id: Int) async throws -> StorePage {
        try Self.readPage(await get("appdetails", ["appids": "\(id)"]), id: id)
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
            let name: String
            let short_description: String?, header_image: String?, is_free: Bool?, price_overview: Price?
            let platforms: [String: Bool]?, genres: [Genre]?, screenshots: [Shot]?, release_date: Release?, achievements: Count?
        }
        guard let body = try JSONDecoder().decode([String: Entry].self, from: data)["\(id)"]?.data else { throw APIError.unreadable }
        return StorePage(
            id: id, name: body.name, about: Format.plain(body.short_description ?? ""), price: body.price_overview,
            free: body.is_free ?? false,
            platforms: Platforms(mac: body.platforms?["mac"] ?? false, windows: body.platforms?["windows"] ?? false,
                                 linux: body.platforms?["linux"] ?? false),
            genres: (body.genres ?? []).map(\.description), released: body.release_date?.date ?? "",
            achievements: body.achievements?.total, header: body.header_image.flatMap(URL.init(string:)),
            photos: (body.screenshots ?? []).compactMap { shot in
                URL(string: shot.path_thumbnail).map { StorePage.Photo(small: $0, full: shot.path_full.flatMap(URL.init(string:)) ?? $0) }
            })
    }
}
