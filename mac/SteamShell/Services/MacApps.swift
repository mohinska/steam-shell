import AppKit
import CoreServices
import UniformTypeIdentifiers

/// Apps of this Mac: when they were used, starting them, choosing one by hand. Nothing leaves the Mac.
enum MacApps {
    static func games(added: [String], hidden: Set<String>) async -> [MacGame] {
        await Task.detached(priority: .userInitiated) {
            let folders = [URL(filePath: "/Applications"), URL.homeDirectory.appending(path: "Applications")]
            return MacGame.find(in: folders, added: added, hidden: hidden).map { game in
                var game = game
                game.lastUsed = lastUsed(game.path)
                return game
            }
        }.value
    }

    /// macOS itself remembers when an app was opened last.
    private static func lastUsed(_ path: String) -> Date? {
        guard let item = MDItemCreate(nil, path as CFString) else { return nil }
        return MDItemCopyAttribute(item, kMDItemLastUsedDate) as? Date
    }

    @MainActor
    static func open(_ game: MacGame) async -> Bool {
        (try? await NSWorkspace.shared.openApplication(at: game.url, configuration: NSWorkspace.OpenConfiguration())) != nil
    }

    @MainActor
    static func showInFinder(_ game: MacGame) { NSWorkspace.shared.activateFileViewerSelecting([game.url]) }

    /// Many games do not say that they are games; then the person points at them.
    @MainActor
    static func choose() -> [String] {
        let panel = NSOpenPanel()
        panel.message = "Choose games to show in the library"
        panel.prompt = "Add"
        panel.allowedContentTypes = [.applicationBundle]
        panel.allowsMultipleSelection = true
        panel.directoryURL = URL(filePath: "/Applications")
        return panel.runModal() == .OK ? panel.urls.map(MacGame.plain) : []
    }
}
