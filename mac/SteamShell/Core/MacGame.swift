import Foundation

/// A game that is on this Mac without Steam: from the App Store, Epic, GOG or a disk image.
struct MacGame: Identifiable, Hashable, Sendable {
    let path: String
    let name: String
    let bundle: String
    /// its number in the App Store, known for games of iPhone and iPad
    var appStoreId: Int?
    let version: String
    /// "Role-playing", "Puzzle"; empty when the app does not say
    let kind: String
    let fromAppStore: Bool
    var lastUsed: Date?

    var id: String { path }
    var url: URL { URL(filePath: path) }

    /// Reads what an app says about itself. Nil when it is not a game, unless the person has added it.
    static func read(_ app: URL, added: Bool = false) -> MacGame? {
        if let info = plist(app.appending(path: "Contents/Info.plist")) {
            let id = info["CFBundleIdentifier"] as? String ?? ""
            let category = info["LSApplicationCategoryType"] as? String ?? ""
            guard added || (category.hasSuffix("games") && !id.hasPrefix("com.valvesoftware.") && !id.hasPrefix("com.mohinska.steamshell")) else { return nil }
            let receipt = app.appending(path: "Contents/_MASReceipt/receipt").path(percentEncoded: false)
            return MacGame(path: plain(app), name: title(app, info), bundle: id,
                           version: info["CFBundleShortVersionString"] as? String ?? "", kind: kind(category),
                           fromAppStore: FileManager.default.fileExists(atPath: receipt))
        }
        // games for iPhone and iPad lie in a wrapper, with a note of the App Store beside them
        let wrapper = app.appending(path: "Wrapper")
        guard let note = plist(wrapper.appending(path: "iTunesMetadata.plist")) else { return nil }
        let genres = [note["genre"] as? String ?? ""] + ((note["subgenres"] as? [[String: Any]])?.compactMap { $0["genre"] as? String } ?? [])
        guard added || genres.contains("Games") || note["genreId"] as? Int == 6014 else { return nil }
        return MacGame(path: plain(app), name: note["itemName"] as? String ?? title(app, [:]),
                       bundle: note["softwareVersionBundleId"] as? String ?? "", appStoreId: note["itemId"] as? Int,
                       version: note["bundleShortVersionString"] as? String ?? "", kind: genres.first { !$0.isEmpty && $0 != "Games" } ?? "",
                       fromAppStore: true)
    }

    /// "public.app-category.role-playing-games" -> "Role-playing"
    static func kind(_ category: String) -> String {
        guard let last = category.split(separator: ".").last, last.hasSuffix("-games") else { return "" }
        let word = last.dropLast("-games".count)
        return word.prefix(1).uppercased() + word.dropFirst()
    }

    /// All games in the folders for apps; a folder inside is looked into too, but no deeper.
    static func find(in folders: [URL], added: [String] = [], hidden: Set<String> = []) -> [MacGame] {
        let files = FileManager.default
        func list(_ folder: URL) -> [URL] {
            (try? files.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles])) ?? []
        }
        var found: [MacGame] = [], seen: Set<String> = []
        func take(_ game: MacGame?) {
            guard let game, !hidden.contains(game.path), seen.insert(game.path).inserted else { return }
            found.append(game)
        }
        for item in folders.flatMap(list) {
            if item.pathExtension == "app" {
                take(read(item))
            } else if (try? item.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true {
                for inside in list(item) where inside.pathExtension == "app" { take(read(inside)) }
            }
        }
        for path in added { take(read(URL(filePath: path), added: true)) }
        return found
    }

    /// The path without a slash at the end: folders have one or not, depending on who asks.
    static func plain(_ app: URL) -> String {
        let path = app.path(percentEncoded: false)
        return path.hasSuffix("/") ? String(path.dropLast()) : path
    }

    private static func title(_ app: URL, _ info: [String: Any]) -> String {
        let name = info["CFBundleDisplayName"] as? String ?? info["CFBundleName"] as? String ?? ""
        return name.isEmpty ? app.deletingPathExtension().lastPathComponent : name
    }

    private static func plist(_ file: URL) -> [String: Any]? {
        guard let data = try? Data(contentsOf: file) else { return nil }
        return (try? PropertyListSerialization.propertyList(from: data, format: nil)) as? [String: Any]
    }
}
