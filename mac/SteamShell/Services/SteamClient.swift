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
        var libraries = [home]
        if let text = try? String(contentsOf: home.appending(path: "steamapps/libraryfolders.vdf"), encoding: .utf8) {
            libraries += (KeyValues.parse(text)["libraryfolders"]?.items.values.compactMap { $0["path"]?.text } ?? [])
                .map { URL(filePath: $0) }
        }
        var ids: Set<Int> = []
        for library in libraries {
            let names = (try? FileManager.default.contentsOfDirectory(atPath: library.appending(path: "steamapps").path())) ?? []
            for name in names where name.hasPrefix("appmanifest_") && name.hasSuffix(".acf") {
                if let id = Int(name.dropFirst("appmanifest_".count).dropLast(".acf".count)) { ids.insert(id) }
            }
        }
        return ids
    }

    enum Request {
        case play(Int), install(Int), store(Int), account

        var url: URL {
            switch self {
            case .play(let id): URL(string: "steam://rungameid/\(id)")!
            case .install(let id): URL(string: "steam://install/\(id)")!
            case .store(let id): URL(string: "steam://store/\(id)")!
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
            config.arguments = ["-silent"] // only matters when Steam is not running yet
        }
        return (try? await NSWorkspace.shared.open([request.url], withApplicationAt: app, configuration: config)) != nil
    }
}
