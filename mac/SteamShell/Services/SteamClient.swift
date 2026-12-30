import AppKit

/// The real Steam on this Mac: who is signed in, what is installed, and how to ask it to do something.
/// Its files are only read.
enum SteamClient {
    static let bundle = "com.valvesoftware.steam"
    private static let home = URL.applicationSupportDirectory.appending(path: "Steam")

    static var app: URL? { NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundle) }

    struct Account: Equatable { let id: String, name: String }

    static func account(home: URL = home) -> Account? {
        guard let text = try? String(contentsOf: home.appending(path: "config/loginusers.vdf"), encoding: .utf8) else { return nil }
        return readAccount(text)
    }

    static func readAccount(_ text: String) -> Account? {
        let users = KeyValues.parse(text)["users"]?.items ?? [:]
        let recent = users.first { $0.value["MostRecent"]?.text == "1" } ?? users.first
        return recent.map { Account(id: $0.key, name: $0.value["PersonaName"]?.text ?? $0.key) }
    }

    /// Ids of the games on the disks of this Mac.
    static func installed(home: URL = home) -> Set<Int> {
        var ids: Set<Int> = []
        for library in libraries(home) {
            let folder = library.appending(path: "steamapps")
            let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
            for file in files where file.lastPathComponent.hasPrefix("appmanifest_") && file.pathExtension == "acf" {
                guard let text = try? String(contentsOf: file, encoding: .utf8) else { continue }
                let state = KeyValues.parse(text)["AppState"]
                // 4 means that the game can be played, also while an update waits
                if let id = state?["appid"]?.text.flatMap(Int.init), let flags = state?["StateFlags"]?.text.flatMap(Int.init), flags & 4 != 0 {
                    ids.insert(id)
                }
            }
        }
        return ids
    }

    /// The app of an installed game. nil when it is not clear which one it is: then Steam knows better.
    static func app(of id: Int, home: URL = home) -> URL? {
        for library in libraries(home) {
            let apps = library.appending(path: "steamapps")
            guard let text = try? String(contentsOf: apps.appending(path: "appmanifest_\(id).acf"), encoding: .utf8),
                  let name = KeyValues.parse(text)["AppState"]?["installdir"]?.text, !name.isEmpty, !name.contains("..") else { continue }
            let folder = apps.appending(path: "common").appending(path: name)
            var found: [URL] = []
            for item in inside(folder) {
                if item.pathExtension == "app" { found.append(item) } else if item.hasDirectoryPath { found += inside(item).filter { $0.pathExtension == "app" } }
            }
            if found.count == 1 { return found[0] }
            let others = ["crash", "helper", "uninstall", "setup", "config", "editor", "server"]
            let games = found.filter { app in !others.contains { app.lastPathComponent.lowercased().contains($0) } }
            if games.count == 1 { return games[0] }
            return games.first { $0.deletingPathExtension().lastPathComponent.lowercased() == name.lowercased() }
        }
        return nil
    }

    private static func inside(_ folder: URL) -> [URL] {
        (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.isDirectoryKey], options: .skipsHiddenFiles)) ?? []
    }

    /// Opens a game itself. With its number at hand it finds a Steam that is running, for hours and achievements.
    /// Returns false when it did not start or ended within a few seconds.
    @MainActor
    static func open(_ app: URL, id: Int) async -> Bool {
        let config = NSWorkspace.OpenConfiguration()
        config.environment = ["SteamAppId": "\(id)", "SteamGameId": "\(id)"]
        guard let game = try? await NSWorkspace.shared.openApplication(at: app, configuration: config) else { return false }
        try? await Task.sleep(for: .seconds(4))
        return !game.isTerminated
    }

    private static func libraries(_ home: URL) -> [URL] {
        var libraries = [home]
        if let text = try? String(contentsOf: home.appending(path: "steamapps/libraryfolders.vdf"), encoding: .utf8) {
            libraries += (KeyValues.parse(text)["libraryfolders"]?.items.values.compactMap { $0["path"]?.text } ?? [])
                .map { URL(filePath: $0) }
        }
        return libraries
    }

    enum Request {
        case play(Int), install(Int), store(Int), achievements(Int, account: String), account

        var url: URL {
            switch self {
            case .play(let id): URL(string: "steam://rungameid/\(id)")!
            case .install(let id): URL(string: "steam://install/\(id)")!
            case .store(let id): URL(string: "steam://store/\(id)")!
            case .achievements(let id, let account):
                URL(string: "steam://openurl/https://steamcommunity.com/profiles/\(account)/stats/\(id)/achievements")!
            case .account: URL(string: "steam://settings/account")!
            }
        }

        /// playing should not bring the window of Steam to the front
        var quiet: Bool { if case .play = self { true } else { false } }
    }

    /// Returns false when Steam is not on this Mac.
    @MainActor
    static func ask(_ request: Request, quietly: Bool) async -> Bool {
        guard let app else { return false }
        let config = NSWorkspace.OpenConfiguration()
        if request.quiet, quietly {
            config.activates = false
            if NSRunningApplication.runningApplications(withBundleIdentifier: bundle).isEmpty {
                // games need Steam for the purchase, the hours and achievements, but nobody has to see it
                let start = NSWorkspace.OpenConfiguration()
                start.activates = false
                start.hides = true
                start.arguments = ["-silent"]
                _ = try? await NSWorkspace.shared.openApplication(at: app, configuration: start)
            }
        }
        return (try? await NSWorkspace.shared.open([request.url], withApplicationAt: app, configuration: config)) != nil
    }
}
