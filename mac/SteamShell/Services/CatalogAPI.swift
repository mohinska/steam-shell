import Foundation

/// Names, prices and pictures of many games at once, and the public wishlist. No key is sent.
struct CatalogAPI: Sendable {
    struct Item: Sendable, Equatable {
        let hit: StoreHit
        /// the tall picture for the library
        let cover: URL?
    }

    private static let base = URL(string: "https://api.steampowered.com")!
    let region: String

    static func currency(_ region: String) -> String {
        ["UA": "UAH", "PL": "PLN", "DE": "EUR", "GB": "GBP"][region] ?? "USD"
    }

    func wishlist(_ account: String) async throws -> [Int] {
        var url = Self.base.appending(path: "IWishlistService/GetWishlist/v1/")
        url.append(queryItems: [URLQueryItem(name: "steamid", value: account)])
        return try Self.readWishlist(await Web.data(url))
    }

    func items(_ ids: [Int]) async throws -> [Int: Item] {
        var all: [Int: Item] = [:]
        for start in stride(from: 0, to: ids.count, by: 50) {
            let part = ids[start..<min(start + 50, ids.count)].map { ["appid": $0] }
            let ask: [String: Any] = [
                "ids": part, "context": ["language": "english", "country_code": region],
                "data_request": ["include_assets": true, "include_platforms": true],
            ]
            let text = String(decoding: try JSONSerialization.data(withJSONObject: ask), as: UTF8.self)
            var url = Self.base.appending(path: "IStoreBrowseService/GetItems/v1/")
            url.append(queryItems: [URLQueryItem(name: "input_json", value: text)])
            let found = try Self.readItems(await Web.data(url), currency: Self.currency(region))
            all.merge(found) { _, new in new }
        }
        return all
    }

    static func readWishlist(_ data: Data) throws -> [Int] {
        struct Answer: Decodable {
            struct Body: Decodable { let items: [Item]? }
            struct Item: Decodable { let appid: Int, priority: Int? }
            let response: Body
        }
        let items = try JSONDecoder().decode(Answer.self, from: data).response.items ?? []
        return items.map(\.appid)
    }

    static func readItems(_ data: Data, currency: String) throws -> [Int: Item] {
        /// Steam writes big numbers as text
        struct Number: Decodable {
            let value: Int
            init(from decoder: Decoder) throws {
                let box = try decoder.singleValueContainer()
                if let number = try? box.decode(Int.self) { value = number } else { value = Int(try box.decode(String.self)) ?? 0 }
            }
        }
        struct Answer: Decodable { struct Body: Decodable { let store_items: [Entry]? }; let response: Body }
        struct Entry: Decodable {
            struct Offer: Decodable { let final_price_in_cents: Number?, original_price_in_cents: Number? }
            struct Assets: Decodable { let asset_url_format: String?, header: String?, library_capsule: String? }
            struct Platforms: Decodable { let mac: Bool? }
            let appid: Int?, name: String?, best_purchase_option: Offer?, assets: Assets?, platforms: Platforms?, is_free: Bool?
        }
        var all: [Int: Item] = [:]
        for entry in try JSONDecoder().decode(Answer.self, from: data).response.store_items ?? [] {
            guard let id = entry.appid, let name = entry.name else { continue }
            func picture(_ file: String?) -> URL? {
                guard let file, let format = entry.assets?.asset_url_format else { return nil }
                return URL(string: "https://shared.akamai.steamstatic.com/store_item_assets/" + format.replacingOccurrences(of: "${FILENAME}", with: file))
            }
            var price: Price?
            if let final = entry.best_purchase_option?.final_price_in_cents?.value {
                price = Price(currency: currency, initial: entry.best_purchase_option?.original_price_in_cents?.value ?? final, final: final)
            } else if entry.is_free == true {
                price = Price(currency: currency, initial: 0, final: 0)
            }
            all[id] = Item(hit: StoreHit(id: id, name: name, price: price, image: picture(entry.assets?.header), mac: entry.platforms?.mac ?? false),
                           cover: picture(entry.assets?.library_capsule))
        }
        return all
    }
}
