import Foundation

/// What the app shows before the network answers: the library, achievements and the profile, per account.
struct DiskCache: Sendable {
    let folder: URL

    init(account: String, root: URL = .applicationSupportDirectory.appending(path: "SteamShell")) {
        folder = root.appending(path: account.filter(\.isNumber))
    }

    func read<T: Decodable>(_ type: T.Type, _ name: String) -> T? {
        guard let data = try? Data(contentsOf: file(name)) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }

    func write<T: Encodable>(_ value: T, _ name: String) {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try? JSONEncoder().encode(value).write(to: file(name), options: .atomic)
    }

    private func file(_ name: String) -> URL { folder.appending(path: name + ".json") }
}
