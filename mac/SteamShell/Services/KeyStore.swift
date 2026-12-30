import Foundation
import Security

/// The Web API key: a file that only this user of the Mac can read, never in the settings or the repository.
/// Not the Keychain: without an Apple certificate macOS takes every new build for a stranger and asks for the password.
struct KeyStore {
    static let shared = KeyStore()
    let file: URL

    init(folder: URL = .applicationSupportDirectory.appending(path: "SteamShell")) { file = folder.appending(path: "web-api-key") }

    func read() -> String? {
        guard let data = try? Data(contentsOf: file), let key = String(data: data, encoding: .utf8), !key.isEmpty else { return nil }
        return key
    }

    func save(_ key: String) -> Bool {
        let files = FileManager.default
        try? files.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? files.removeItem(at: file)
        // the rights are there from the start, not added afterwards
        guard files.createFile(atPath: file.path, contents: Data(key.utf8), attributes: [.posixPermissions: 0o600]) else { return false }
        var file = file, values = URLResourceValues()
        values.isExcludedFromBackup = true
        try? file.setResourceValues(values)
        return true
    }

    /// Versions up to 30 had the key in the Keychain. It moves here once, and macOS asks for the password one last time.
    func readOrMove() -> String? {
        if let key = read() { return key }
        let item: [CFString: Any] = [
            kSecClass: kSecClassGenericPassword,
            kSecAttrService: "com.mohinska.steamshell",
            kSecAttrAccount: "steam-web-api-key",
        ]
        var result: CFTypeRef?
        let ask = item.merging([kSecReturnData: true, kSecMatchLimit: kSecMatchLimitOne]) { $1 }
        guard SecItemCopyMatching(ask as CFDictionary, &result) == errSecSuccess, let data = result as? Data,
              let key = String(data: data, encoding: .utf8) else { return nil }
        if save(key) { SecItemDelete(item as CFDictionary) }
        return key
    }
}
