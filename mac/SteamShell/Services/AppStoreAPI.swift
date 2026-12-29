import Foundation

/// What the App Store says about a game.
struct AppStorePage: Codable, Hashable, Sendable {
    let about: String
    let developer: String
    let genres: [String]
    let rating: Double?
    let ratings: Int
    let released: Date?
    let updated: Date?
    let news: String
    let size: Int
    let languages: [String]
    let photos: [StorePage.Photo]
    let link: URL?
    let website: URL?
}

/// The open catalogue of Apple. No key; it learns which game is asked about, and only games from the App Store are.
struct AppStoreAPI: Sendable {
    /// two letters of the country
    let region: String

    /// Nil when the App Store does not have the game, here or in the United States.
    func page(_ game: MacGame) async throws -> AppStorePage? {
        for country in region == "US" ? ["US"] : [region, "US"] {
            // a game for iPhone and iPad has a number; one for the Mac is looked for among the apps for the Mac first
            for entity in game.appStoreId == nil ? ["macSoftware", nil] : [nil] {
                var url = URL(string: "https://itunes.apple.com/lookup")!
                url.append(queryItems: [
                    game.appStoreId.map { URLQueryItem(name: "id", value: "\($0)") } ?? URLQueryItem(name: "bundleId", value: game.bundle),
                    URLQueryItem(name: "country", value: country.lowercased()),
                ] + (entity.map { [URLQueryItem(name: "entity", value: $0)] } ?? []))
                if let page = try Self.read(await Web.data(url)) { return page }
            }
        }
        return nil
    }

    static func read(_ data: Data) throws -> AppStorePage? {
        struct Answer: Decodable { let results: [Item] }
        struct Item: Decodable {
            let description: String?, artistName: String?, genres: [String]?, averageUserRating: Double?, userRatingCount: Int?
            let releaseDate: String?, currentVersionReleaseDate: String?, releaseNotes: String?, fileSizeBytes: String?
            let languageCodesISO2A: [String]?, screenshotUrls: [String]?, ipadScreenshotUrls: [String]?, trackViewUrl: String?, sellerUrl: String?
        }
        guard let item = try JSONDecoder().decode(Answer.self, from: data).results.first else { return nil }
        let dates = ISO8601DateFormatter(), english = Locale(identifier: "en_US")
        // the pictures of an iPad are wide like those of a Mac, those of an iPhone are narrow
        let shots = [item.ipadScreenshotUrls, item.screenshotUrls].compactMap { $0 }.first { !$0.isEmpty } ?? []
        return AppStorePage(
            about: item.description ?? "", developer: item.artistName ?? "", genres: (item.genres ?? []).filter { $0 != "Games" },
            rating: item.averageUserRating.flatMap { $0 > 0 ? $0 : nil }, ratings: item.userRatingCount ?? 0,
            released: item.releaseDate.flatMap(dates.date(from:)), updated: item.currentVersionReleaseDate.flatMap(dates.date(from:)),
            news: item.releaseNotes ?? "", size: item.fileSizeBytes.flatMap(Int.init) ?? 0,
            languages: (item.languageCodesISO2A ?? []).map { english.localizedString(forLanguageCode: $0) ?? $0 }.sorted(),
            photos: shots.compactMap { address in
                guard let small = URL(string: address) else { return nil }
                // the last part of the address is the size, a bigger one can be asked for
                let big = address.replacingOccurrences(of: "/[0-9]+x[0-9]+(bb)?(\\.[a-z]+)$", with: "/2000x2000$1$2", options: .regularExpression)
                return StorePage.Photo(small: small, full: URL(string: big) ?? small)
            },
            link: item.trackViewUrl.flatMap(URL.init(string:)), website: item.sellerUrl.flatMap { GameLink($0)?.url })
    }
}
