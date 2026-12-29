import AppKit
import Observation
import ServiceManagement

enum Screen: Hashable { case library, achievements, store, account }

enum Theme: String, CaseIterable, Identifiable {
    case system = "System", light = "Light", dark = "Dark"
    var id: String { rawValue }
}

/// One line of the panel that opens with ⌘K.
struct PanelRow: Identifiable, Equatable {
    enum Kind: Equatable { case game(Game), store(StoreHit), screen(Screen), refresh }
    let kind: Kind
    let title: String
    let note: String

    var id: String {
        switch kind {
        case .game(let game): "game-\(game.id)"
        case .store(let hit): "store-\(hit.id)"
        case .screen(let screen): "screen-\(screen)"
        case .refresh: "refresh"
        }
    }
}

/// All state of the app.
@MainActor
@Observable
final class AppModel {
    // MARK: what the views read

    var screen: Screen = .library
    private(set) var games: [Game] = []
    private(set) var achievements: [Int: AchievementSet] = [:]
    private(set) var installed: Set<Int> = []
    private(set) var profile: Profile?
    private(set) var gameId: Int?
    private(set) var art: DotImage?

    private(set) var hits: [StoreHit] = []
    private(set) var hitId: Int?
    private(set) var pages: [Int: StorePage] = [:]
    private(set) var storeProblem: String?

    private(set) var panelOpen = false
    var query = "" { didSet { if query != oldValue { queryChanged() } } }
    private(set) var highlighted = 0
    private(set) var searching = false

    /// the page that asks for the key is shown
    private(set) var connecting = false
    private(set) var connected = false
    private(set) var sample = false
    private(set) var busy = false
    private(set) var status = ""
    private(set) var problem: String?

    var game: Game? { games.first { $0.id == gameId } }
    var hit: StoreHit? { hits.first { $0.id == hitId } }
    var set: AchievementSet? { gameId.flatMap { achievements[$0] } }
    var unlockedInAll: Int { achievements.values.reduce(0) { $0 + $1.doneCount } }

    // MARK: settings

    var theme: Theme { didSet { settings.set(theme.rawValue, forKey: "theme"); applyTheme() } }
    var region: String { didSet { settings.set(region, forKey: "region"); regionChanged() } }
    var quietSteam: Bool { didSet { settings.set(quietSteam, forKey: "quietSteam") } }
    var hotKey: HotKey.Choice {
        didSet {
            settings.set(hotKey.rawValue, forKey: "hotKey")
            if !HotKey.shared.use(hotKey) { status = "\(hotKey.rawValue) is taken by another app" }
        }
    }
    var atLogin: Bool {
        get { access(keyPath: \.atLogin); return SMAppService.mainApp.status == .enabled }
        set {
            withMutation(keyPath: \.atLogin) {
                do {
                    if newValue { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
                } catch {
                    status = "macOS did not allow this"
                }
            }
        }
    }

    private let settings = UserDefaults.standard
    private var api: SteamAPI?
    private var cache: DiskCache?
    private var synced: Date = .distantPast
    private var artTask: Task<Void, Never>?
    private var detailTask: Task<Void, Never>?
    private var searchTask: Task<Void, Never>?
    private var syncTask: Task<Void, Never>?

    init() {
        let settings = UserDefaults.standard
        theme = Theme(rawValue: settings.string(forKey: "theme") ?? "") ?? .system
        region = settings.string(forKey: "region") ?? "UA"
        quietSteam = settings.object(forKey: "quietSteam") as? Bool ?? true
        hotKey = HotKey.Choice(rawValue: settings.string(forKey: "hotKey") ?? "") ?? .controlOptionS
    }

    func start() {
        applyTheme()
        if SampleData.asked { return startSample() }
        HotKey.shared.use(hotKey)
        guard let account = settings.string(forKey: "steamId"), let key = Keychain.read() else {
            connecting = true
            return
        }
        open(account: account, key: key)
        Task { await refresh() }
    }

    // MARK: the account

    /// `account` is a number, a link to a profile or the name from such a link. Returns true when it worked.
    func connect(key: String, account: String) async -> Bool {
        let key = key.trimmingCharacters(in: .whitespacesAndNewlines)
        problem = nil
        guard key.count == 32, key.allSatisfy(\.isHexDigit) else {
            problem = "A key has 32 characters, digits and letters from A to F."
            return false
        }
        busy = true
        defer { busy = false }
        do {
            let id: String
            switch Self.readAccount(account) {
            case .number(let number): id = number
            case .name(let name): id = try await SteamAPI.resolve(name: name, key: key)
            case nil:
                problem = "Paste a link to your Steam profile or its 17-digit number."
                return false
            }
            let api = SteamAPI(key: key, steamId: id)
            let games = try await api.games()
            guard Keychain.save(key) else {
                problem = "The key could not be saved in the Keychain."
                return false
            }
            settings.set(id, forKey: "steamId")
            open(account: id, key: key)
            cache?.write(games, "games")
            show(games: games)
            connecting = false
            busy = false // the full sync does not run while something else does
            await refresh()
            return true
        } catch {
            problem = Self.explain(error)
            return false
        }
    }

    enum AccountText: Equatable { case number(String), name(String) }

    nonisolated static func readAccount(_ text: String) -> AccountText? {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let last = text.split(separator: "/").last.map(String.init) ?? ""
        if last.count == 17, last.allSatisfy(\.isNumber) { return .number(last) }
        if text.contains("/id/"), !last.isEmpty { return .name(last) }
        return !text.isEmpty && text.allSatisfy { $0.isLetter || $0.isNumber || $0 == "_" || $0 == "-" } ? .name(text) : nil
    }

    func changeKey() { problem = nil; connecting = true }
    func cancelConnecting() { if connected || sample { connecting = false } }

    func startSample() {
        sample = true
        connecting = false
        profile = SampleData.profile
        achievements = SampleData.achievements()
        hits = SampleData.hits("")
        pages = Dictionary(uniqueKeysWithValues: SampleData.pages.map { ($0.id, $0) })
        hitId = hits.first?.id
        show(games: SampleData.games())
        installed = Set(games.map(\.id))
        status = "Sample games"
    }

    private func open(account: String, key: String) {
        if sample {
            (sample, games, achievements, hits, pages, hitId, gameId) = (false, [], [:], [], [:], nil, nil)
        }
        connected = true
        api = SteamAPI(key: key, steamId: account)
        let cache = DiskCache(account: account)
        self.cache = cache
        profile = cache.read(Profile.self, "profile")
        achievements = cache.read([Int: AchievementSet].self, "achievements") ?? [:]
        installed = SteamClient.installed()
        show(games: cache.read([Game].self, "games") ?? [])
    }

    // MARK: loading

    func refresh() async {
        guard let api, !busy else { return }
        busy = true
        status = "Syncing"
        defer { busy = false }
        do {
            async let profile = api.profile()
            let games = try await api.games()
            cache?.write(games, "games")
            show(games: games)
            installed = SteamClient.installed()
            if let profile = try? await profile {
                self.profile = profile
                cache?.write(profile, "profile")
            }
            synced = .now
            status = "Synced just now"
            syncAchievements()
        } catch {
            status = Self.explain(error)
        }
    }

    /// Coming back to the app after a game: the hours and achievements may be new.
    func becameActive() {
        guard connected, !connecting, Date.now.timeIntervalSince(synced) > 60 else { return }
        Task { await refresh() }
    }

    private func show(games: [Game]) {
        self.games = games
        if game == nil { gameId = games.first?.id }
        showGame()
    }

    /// Counts for the list: only games played since the last time are asked about, four at once.
    private func syncAchievements() {
        guard let api else { return }
        syncTask?.cancel()
        let old = games.filter { game in
            guard game.minutes > 0 else { return false }
            guard let known = achievements[game.id] else { return true }
            return (game.lastPlayed ?? .distantPast) > known.fetched
        }.map(\.id)
        guard !old.isEmpty else { return }
        syncTask = Task {
            var hidden = false
            for start in stride(from: 0, to: old.count, by: 4) {
                let part = old[start..<min(start + 4, old.count)]
                let answers = await withTaskGroup(of: (Int, Result<AchievementSet, Error>).self) { group in
                    for id in part {
                        group.addTask {
                            do { return (id, .success(try await api.achievements(id))) } catch { return (id, .failure(error)) }
                        }
                    }
                    var all: [(Int, Result<AchievementSet, Error>)] = []
                    for await answer in group { all.append(answer) }
                    return all
                }
                if Task.isCancelled { return }
                for (id, answer) in answers {
                    switch answer {
                    case .success(let set): keep(set, for: id)
                    case .failure(let error): if error as? APIError == .hidden { hidden = true }
                    }
                }
                status = "Achievements, \(min(start + 4, old.count)) of \(old.count) games"
                if hidden { break }
            }
            cache?.write(achievements, "achievements")
            status = hidden ? "Achievements are private: set Game details to Public in Steam" : "Synced just now"
            showGame()
        }
    }

    /// New answers know less than old ones: the pictures and shares already there stay.
    private func keep(_ new: AchievementSet, for id: Int) {
        guard !new.complete, let old = achievements[id] else { achievements[id] = new; return }
        achievements[id] = Self.merge(new: new, old: old)
    }

    nonisolated static func merge(new: AchievementSet, old: AchievementSet) -> AchievementSet {
        let known = Dictionary(old.items.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        var set = new
        for index in set.items.indices {
            guard let before = known[set.items[index].id] else { continue }
            set.items[index].share = set.items[index].share ?? before.share
            set.items[index].icon = set.items[index].icon ?? before.icon
            set.items[index].iconLocked = set.items[index].iconLocked ?? before.iconLocked
        }
        set.complete = old.complete && set.items.allSatisfy { known[$0.id] != nil }
        return set
    }

    private func showGame() {
        guard let id = gameId, screen != .store else { return }
        showArt(id, other: nil)
        detailTask?.cancel()
        guard let api, achievements[id]?.complete != true else { return }
        detailTask = Task {
            try? await Task.sleep(for: .milliseconds(150)) // not for every game passed on the way
            guard !Task.isCancelled, let set = try? await api.allAboutAchievements(id), !Task.isCancelled else { return }
            keep(set, for: id)
            cache?.write(achievements, "achievements")
        }
    }

    private func showArt(_ id: Int, other: URL?) {
        artTask?.cancel()
        if sample { art = .scene(seed: id); return }
        artTask = Task {
            if let known = await Art.shared.cached(id) {
                if !Task.isCancelled { art = known }
                return
            }
            try? await Task.sleep(for: .milliseconds(80))
            if Task.isCancelled { return }
            let image = await Art.shared.dots(id, other: other)
            if !Task.isCancelled { art = image ?? .scene(seed: id) }
        }
    }

    // MARK: the store

    private func showHit() {
        guard let hit else { return }
        storeProblem = nil
        showArt(hit.id, other: pages[hit.id]?.header)
        guard !sample, pages[hit.id] == nil else { return }
        detailTask?.cancel()
        let store = StoreAPI(region: region)
        detailTask = Task {
            try? await Task.sleep(for: .milliseconds(200))
            if Task.isCancelled { return }
            do {
                let page = try await store.page(hit.id)
                guard !Task.isCancelled else { return }
                pages[hit.id] = page
                showArt(hit.id, other: page.header)
            } catch {
                if !Task.isCancelled { storeProblem = "The page did not load. Open it in Steam instead." }
            }
        }
    }

    private func regionChanged() {
        guard !sample else { return }
        pages = [:]
        hits = []
        hitId = nil
    }

    func owns(_ id: Int) -> Bool { games.contains { $0.id == id } }

    // MARK: the panel

    var rows: [PanelRow] {
        let text = query.trimmingCharacters(in: .whitespaces)
        var rows = Search.games(games, text).prefix(5).map { game in
            let set = achievements[game.id]
            let count = set.map { $0.total > 0 ? ", \($0.doneCount)/\($0.total)" : "" } ?? ""
            return PanelRow(kind: .game(game), title: game.name, note: "Library" + count)
        }
        if !text.isEmpty {
            rows += hits.filter { !owns($0.id) }.prefix(5).map {
                PanelRow(kind: .store($0), title: $0.name, note: "Store, " + Format.price($0.price))
            }
        }
        let commands: [PanelRow] = [
            PanelRow(kind: .screen(.library), title: "Open library", note: "⌘1"),
            PanelRow(kind: .screen(.store), title: "Open store", note: "⌘2"),
            PanelRow(kind: .screen(.account), title: "Open account", note: "⌘3"),
            PanelRow(kind: .refresh, title: "Sync with Steam", note: "⌘R"),
        ]
        return rows + commands.filter { !text.isEmpty && (Search.rank($0.title, text) ?? 9) < 2 }
    }

    func togglePanel() { panelOpen ? closePanel() : openPanel() }

    func openPanel() {
        guard !connecting else { return }
        query = ""
        highlighted = 0
        panelOpen = true
    }

    func closePanel() {
        panelOpen = false
        if screen == .store { showHit() } // the search may have changed the list behind the panel
    }
    func highlight(_ index: Int) { highlighted = index }

    private func queryChanged() {
        highlighted = 0
        searchTask?.cancel()
        let text = query.trimmingCharacters(in: .whitespaces)
        if sample {
            if !text.isEmpty { hits = SampleData.hits(text) }
            return
        }
        guard text.count > 1 else { searching = false; return }
        searching = true
        let store = StoreAPI(region: region)
        searchTask = Task {
            try? await Task.sleep(for: .milliseconds(220)) // until the typing pauses
            if Task.isCancelled { return }
            let found = try? await store.search(text)
            if Task.isCancelled { return }
            if let found { hits = found; hitId = found.first?.id }
            searching = false
        }
    }

    func choose(_ row: PanelRow) {
        panelOpen = false
        switch row.kind {
        case .game(let game): screen = .library; select(game: game.id)
        case .store(let hit): screen = .store; select(hit: hit.id)
        case .screen(let screen): go(screen)
        case .refresh: Task { await refresh() }
        }
    }

    // MARK: moving around

    func select(game id: Int) {
        gameId = id
        if screen == .store || screen == .account { screen = .library }
        showGame()
    }

    func select(hit id: Int) {
        hitId = id
        showHit()
    }

    func go(_ next: Screen) {
        panelOpen = false
        screen = next
        if next == .store {
            if hit == nil { hitId = hits.first?.id }
            showHit()
        } else {
            showGame()
        }
    }

    private func move(_ step: Int) {
        if panelOpen {
            highlighted = min(max(highlighted + step, 0), max(rows.count - 1, 0))
        } else if screen == .store {
            if let next = Self.neighbour(of: hitId, in: hits.map(\.id), step) { select(hit: next) }
        } else if screen != .account {
            if let next = Self.neighbour(of: gameId, in: games.map(\.id), step) { select(game: next) }
        }
    }

    nonisolated static func neighbour(of id: Int?, in ids: [Int], _ step: Int) -> Int? {
        guard !ids.isEmpty else { return nil }
        guard let id, let index = ids.firstIndex(of: id) else { return ids.first }
        let next = min(max(index + step, 0), ids.count - 1)
        return next == index ? nil : ids[next]
    }

    /// Returns false when the key is not for the app, so that it goes on to the text field or the system.
    func handle(_ shortcut: Shortcut) -> Bool {
        if connecting {
            if shortcut == .back, connected || sample { connecting = false; return true }
            return false
        }
        let chosen = panelOpen ? rows.indices.contains(highlighted) ? rows[highlighted] : nil : nil
        switch shortcut {
        case .panel: togglePanel()
        case .library: go(.library)
        case .store: go(.store)
        case .account: go(.account)
        case .up: move(-1)
        case .down: move(1)
        case .refresh: Task { await refresh() }
        case .back: panelOpen ? closePanel() : go(.library)
        case .open:
            if panelOpen { if let chosen { choose(chosen) } } else if screen == .library { go(.achievements) } else { return false }
        case .achievements:
            if panelOpen {
                guard case .game(let game) = chosen?.kind else { return true }
                panelOpen = false
                screen = .achievements
                select(game: game.id)
            } else if screen == .library, gameId != nil {
                go(.achievements)
            } else {
                return false
            }
        case .play:
            if panelOpen {
                guard let chosen else { return true }
                choose(chosen)
                if case .game = chosen.kind { mainAction() }
            } else {
                mainAction()
            }
        }
        return true
    }

    // MARK: asking Steam

    var actionTitle: String {
        if screen == .store { return hitId.map(owns) == true ? "Show in library" : "Buy in Steam" }
        return gameId.map(installed.contains) == true ? "Play" : "Install"
    }

    /// The one big button: play or install in the library, buy in the store.
    func mainAction() {
        switch screen {
        case .library, .achievements:
            guard let game else { return }
            let ready = installed.contains(game.id)
            ask(ready ? .play(game.id) : .install(game.id), saying: ready ? "Starting \(game.name)" : "Installing \(game.name) in Steam")
        case .store:
            guard let hit else { return }
            if owns(hit.id) { screen = .library; select(game: hit.id) } else { ask(.store(hit.id), saying: "Opening \(hit.name) in Steam") }
        case .account: break
        }
    }

    func openSteamAccount() { ask(.account, saying: "Opening the settings of Steam") }

    private func ask(_ request: SteamClient.Request, saying text: String) {
        status = text
        if sample { return }
        Task {
            if await !SteamClient.ask(request, quietly: quietSteam) { status = "Steam is not installed on this Mac" }
        }
    }

    // MARK: small things

    private func applyTheme() {
        NSApplication.shared.appearance = switch theme {
        case .system: nil
        case .light: NSAppearance(named: .aqua)
        case .dark: NSAppearance(named: .darkAqua)
        }
    }

    nonisolated static func explain(_ error: Error) -> String {
        switch error as? APIError {
        case .badKey: "Steam did not accept the key."
        case .hidden: "Steam shows no games for this account. Set Game details to Public in the privacy settings of Steam."
        case .http(429): "Too many requests. Steam asks to wait a little."
        case .http(let status): "Steam answered with error \(status)."
        case .unreadable: "Steam sent something unexpected."
        case nil: error is URLError ? "No connection. Showing what was saved." : "Steam sent something unexpected."
        }
    }
}
