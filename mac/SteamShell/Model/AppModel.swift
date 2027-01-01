import AppKit
import Observation
import ServiceManagement

/// `library` has the cards: the games and the wishlist below. `game` is one of the own games, `page` one of the store,
/// `mac` one that is on this Mac without Steam.
enum Screen: Hashable { case library, game, achievements, page, mac, discover, account, studio }

/// Groups of cards; the first three lie one below the other in the library.
enum CardGroup: String, Hashable { case games, mac, wishes, achievements, discover, studio }

enum AchievementFilter: String, CaseIterable { case all = "All", unlocked = "Unlocked", left = "Left" }

enum Theme: String, CaseIterable, Identifiable {
    case light = "Light", system = "System", dark = "Dark"
    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .light: "sun.max.fill"
        case .system: "circle.lefthalf.filled"
        case .dark: "moon.fill"
        }
    }
}

/// One line of the panel that opens with ⌘K.
struct PanelRow: Identifiable, Equatable {
    enum Kind: Equatable { case game(Game), mac(MacGame), store(StoreHit), screen(Screen), refresh }
    let kind: Kind
    let title: String
    let note: String

    var id: String {
        switch kind {
        case .game(let game): "game-\(game.id)"
        case .mac(let game): "mac-\(game.id)"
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
    /// tall pictures of the games, where Steam named them
    private(set) var covers: [Int: URL] = [:]
    /// how many cards or achievements stand side by side, told by the views
    var columns: [CardGroup: Int] = [:]
    /// where the chosen card is
    private(set) var group = CardGroup.games
    var onWishes: Bool { group == .wishes }
    private(set) var folded: Set<CardGroup> = []

    /// games of this Mac that are not from Steam
    private(set) var macGames: [MacGame] = []
    private(set) var macId: String?
    var macGame: MacGame? { macGames.first { $0.id == macId } }
    /// what the App Store says about them, by path
    private(set) var macPages: [String: AppStorePage] = [:]
    private var askedApple: Set<String> = []
    private var macTask: Task<Void, Never>?

    var filter = AchievementFilter.all { didSet { achievementId = shownAchievements.first?.id } }
    private(set) var achievementId: String?
    /// the chosen achievement is shown up close
    private(set) var closeUp = false

    private(set) var hits: [StoreHit] = []
    private(set) var hitId: Int?
    private(set) var wishlist: [StoreHit] = []
    /// signed in to the store, so the wishlist can be changed
    private(set) var signedIn = false
    /// the page of Steam for signing in is shown
    private(set) var signingIn = false
    /// which page of Steam for changing the profile is open
    private(set) var profilePart: ProfilePage.Part?
    @ObservationIgnored private(set) lazy var profilePage = ProfilePage()
    private(set) var signInProblem: String?
    private(set) var pages: [Int: StorePage] = [:]
    /// games like the one of the key; empty when there are none or Steam did not answer
    private(set) var similar: [Int: [StoreHit]] = [:]
    /// asked when a page is opened, kept until the app is closed
    private(set) var reviews: [Int: Reviews] = [:]
    private(set) var storeProblem: String?
    /// which photo of the page is shown over the whole window
    private(set) var photo: Int?
    /// the developer or publisher that is open
    private(set) var studioKey: Studio.Key?
    private(set) var studios: [Studio.Key: Studio] = [:]
    private(set) var studioProblem: String?
    private var studioTask: Task<Void, Never>?
    /// the studios that are followed on Steam, by name
    private(set) var followed: [Followed] = []
    /// all its games are on the way
    private(set) var studioLoading: Studio.Key?
    private enum Place { case game(Int), page(Int, among: [Int]), discover, studio(Studio.Key) }
    /// the way to the page that is open, when it was reached from another one
    private var cameFrom: [Place] = []
    /// the games that lay beside the open one where it was opened; only through these do the arrows lead
    private var among: [Int] = []
    /// games opened from the page of another one, and those beside them
    private var visited: [StoreHit] = []

    /// ⌘B hides it
    var sidebarShown = true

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
    /// how many times Steam was asked for something, so that the button can answer the key too
    private(set) var used = 0
    private(set) var problem: String?
    /// Steam refuses the achievements, because the profile is private
    private(set) var achievementsHidden = false
    /// games whose achievements did not come, without a connection for example
    private(set) var unanswered: Set<Int> = []

    var game: Game? { games.first { $0.id == gameId } }
    var hit: StoreHit? { storeCards.first { $0.id == hitId } }
    /// the wishlist, then what was found, each game once
    private var storeCards: [StoreHit] {
        var seen: Set<Int> = []
        return (wishlist + hits + visited + discovered.map(\.hit) + studioGames).filter { seen.insert($0.id).inserted }
    }

    private var studioGames: [StoreHit] { studioKey.flatMap { studios[$0]?.games } ?? [] }

    /// Free games that were saved. Steam does not take all of them into its wishlist, so the app remembers them itself.
    private var kept: [StoreHit] = []

    private(set) var discovered: [Discover.Found] = []
    private(set) var discovering = false
    private(set) var discoverProblem: String?
    var shownDiscoveries: [Discover.Found] { onlyMac ? discovered.filter(\.hit.mac) : discovered }
    /// what the last search went by, and when it was
    private var deck = Discover.Deck()
    private var discoveredFor: [Int] = []
    private var discoveredAt: Date = .distantPast
    /// what is chosen is a game of the store
    var inStore: Bool { screen == .page || screen == .discover || screen == .studio || (screen == .library && onWishes) }
    var achievement: Achievement? { self.set?.items.first { $0.id == achievementId } }
    var shownAchievements: [Achievement] {
        guard let set else { return [] }
        switch filter {
        case .all: return set.ordered
        case .unlocked: return set.ordered.filter(\.done)
        case .left: return set.left
        }
    }
    var set: AchievementSet? { gameId.flatMap { achievements[$0] } }
    var unlockedInAll: Int { achievements.values.reduce(0) { $0 + $1.doneCount } }

    // MARK: settings

    var theme: Theme { didSet { settings.set(theme.rawValue, forKey: "theme"); applyTheme() } }
    var region: String { didSet { settings.set(region, forKey: "region"); regionChanged() } }
    /// Discover shows only games that run on a Mac
    var onlyMac: Bool {
        didSet {
            settings.set(onlyMac, forKey: "onlyMac")
            if screen == .discover, !shownDiscoveries.contains(where: { $0.id == hitId }) { hitId = shownDiscoveries.first?.id }
        }
    }
    var quietSteam: Bool { didSet { settings.set(quietSteam, forKey: "quietSteam") } }
    /// The game is opened itself. Fast, but hours, achievements and cloud saves need a running Steam.
    var directPlay: Bool { didSet { settings.set(directPlay, forKey: "directPlay") } }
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
    private var pageTask: Task<Void, Never>?
    /// games whose page is as new as this start of the app
    private var asked: Set<Int> = []
    private var syncTask: Task<Void, Never>?
    @ObservationIgnored private(set) lazy var session = SteamSession()
    /// added as soon as the sign-in is done
    private var wishAfterSignIn: Int?

    init() {
        let settings = UserDefaults.standard
        theme = Theme(rawValue: settings.string(forKey: "theme") ?? "") ?? .system
        region = settings.string(forKey: "region") ?? "UA"
        onlyMac = settings.bool(forKey: "onlyMac")
        quietSteam = settings.object(forKey: "quietSteam") as? Bool ?? true
        directPlay = settings.bool(forKey: "directPlay")
        folded = Set((settings.stringArray(forKey: "folded") ?? []).compactMap(CardGroup.init))
        hotKey = HotKey.Choice(rawValue: settings.string(forKey: "hotKey") ?? "") ?? .controlOptionS
    }

    func start() {
        applyTheme()
        if SampleData.asked { return startSample() }
        HotKey.shared.use(hotKey)
        session.signedIn = { [weak self] account in self?.finishSignIn(account) }
        guard let account = settings.string(forKey: "steamId"), let key = KeyStore.shared.readOrMove() else {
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
            guard KeyStore.shared.save(key) else {
                problem = "The key could not be saved on this Mac."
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
        followed = [Followed(id: 1, name: "Sample Studio", picture: nil)]
        achievements = SampleData.achievements()
        hits = []
        visited = []
        wishlist = SampleData.wishlist
        pages = Dictionary(uniqueKeysWithValues: SampleData.pages.map { ($0.id, $0) })
        hitId = wishlist.first?.id
        show(games: SampleData.games())
        installed = Set(games.map(\.id))
        macGames = SampleData.macGames
        macId = macGames.first?.id
        folded = []
        status = "Sample games"
    }

    private func open(account: String, key: String) {
        if sample {
            (sample, games, achievements, hits, wishlist, pages, hitId, gameId) = (false, [], [:], [], [], [:], nil, nil)
            discovered = []
            kept = []
            similar = [:]
        }
        connected = true
        api = SteamAPI(key: key, steamId: account)
        let cache = DiskCache(account: account)
        self.cache = cache
        profile = cache.read(Profile.self, "profile")
        achievements = cache.read([Int: AchievementSet].self, "achievements") ?? [:]
        wishlist = cache.read([StoreHit].self, "wishlist") ?? []
        kept = cache.read([StoreHit].self, "kept") ?? []
        followed = cache.read([Followed].self, "followed") ?? []
        if let saved = cache.read(SavedDiscoveries.self, "discoveries") { (discovered, deck, discoveredFor, discoveredAt) = (saved.found, saved.deck, saved.seeds, saved.date) }
        macPages = cache.read([String: AppStorePage].self, "appstore") ?? [:]
        pages = cache.read([Int: StorePage].self, "pages") ?? [:]
        covers = cache.read([Int: URL].self, "covers") ?? [:]
        installed = SteamClient.installed()
        Task { await findMacGames() }
        show(games: cache.read([Game].self, "games") ?? [])
    }

    // MARK: loading

    func refresh() async {
        similar = similar.filter { !$0.value.isEmpty } // ask again where nothing came
        guard let api, !busy else { return }
        busy = true
        status = "Syncing"
        unanswered = []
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
            await findMacGames()
            await loadCovers()
            await syncWishlist()
        } catch {
            status = Self.explain(error)
        }
    }

    /// Coming back to the app after a game: the hours and achievements may be new.
    func becameActive() {
        guard connected, !connecting else { return }
        installed = SteamClient.installed() // something may have been installed meanwhile
        Task { await findMacGames() }
        guard Date.now.timeIntervalSince(synced) > 60 else { return }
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
            achievementsHidden = hidden
            cache?.write(achievements, "achievements")
            status = hidden ? "Achievements are private" : "Synced just now"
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
        guard let id = gameId, !inStore else { return }
        showArt(id, other: nil)
        if screen == .game { loadPage(id) }
        detailTask?.cancel()
        guard let api, achievements[id]?.complete != true else { return }
        detailTask = Task {
            try? await Task.sleep(for: .milliseconds(150)) // not for every game passed on the way
            if Task.isCancelled { return }
            let answer = try? await api.allAboutAchievements(id)
            if Task.isCancelled { return }
            guard let set = answer else { unanswered.insert(id); return }
            unanswered.remove(id)
            keep(set, for: id)
            cache?.write(achievements, "achievements")
        }
    }

    /// The page of an own game: the systems, requirements and links. The saved one is shown at once.
    private func loadPage(_ id: Int) {
        guard !asked.contains(id) else { return }
        if sample { pages[id] = game.map(SampleData.page(of:)); return }
        pageTask?.cancel()
        pageTask = Task {
            try? await Task.sleep(for: .milliseconds(150))
            guard !Task.isCancelled, let page = try? await page(id) else { return }
            asked.insert(id)
            pages[id] = page
            cache?.write(pages.filter { owns($0.key) }, "pages")
        }
    }

    /// The page comes without the links to YouTube and others; they are a second request, and may be missing.
    private func page(_ id: Int) async throws -> StorePage {
        async let links = try? CatalogAPI(region: region).links(id)
        var page = try await StoreAPI(region: region).page(id)
        for link in await links ?? [] where !page.links.contains(where: { $0.url == link.url }) { page.links.append(link) }
        // some games have hundreds
        let ids = Array(page.dlcIds.prefix(40))
        if !ids.isEmpty {
            let found = (try? await CatalogAPI(region: region).items(ids)) ?? [:]
            page.dlc = ids.compactMap { found[$0]?.hit }
        }
        return page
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

    // MARK: discover

    private struct SavedDiscoveries: Codable { let found: [Discover.Found], deck: Discover.Deck, seeds: [Int], date: Date }

    /// Shows other games when asked again, after a day, or when the saved games have changed, but then not within
    /// ten minutes. Steam is asked only when the games found before have all been shown.
    func discover(again: Bool = false) {
        if sample {
            discovered = again ? discovered.reversed() : SampleData.discoveries
            if again { hitId = shownDiscoveries.first?.id }
            return
        }
        var deck = deck
        var seeds = Discover.seeds(wishlist: wishlist, games: games, turn: deck.turn)
        guard !seeds.isEmpty, !discovering else { return }
        let changed = seeds.map(\.id).sorted() != discoveredFor
        let age = Date.now.timeIntervalSince(discoveredAt)
        // not after every game saved right here, or the cards would jump under the hand
        guard again || age > 86400 || (changed && age > 600) else { return }
        discovering = true
        discoverProblem = nil
        let region = region
        let known = Set(games.map(\.id) + wishlist.map(\.id))
        Task {
            defer { discovering = false }
            var matches = changed ? nil : deck.deal(without: known)
            if matches == nil {
                if !changed {
                    deck.turn += 1
                    seeds = Discover.seeds(wishlist: wishlist, games: games, turn: deck.turn)
                }
                deck.pool = Discover.rank(await askSimilar(to: seeds, region: region), without: known)
                matches = deck.deal(without: known)
                if matches == nil { // everything was shown once, so from the beginning
                    deck.seen = []
                    matches = deck.deal(without: known, fewWillDo: true)
                }
            }
            guard let matches, let items = try? await CatalogAPI(region: region).items(matches.map(\.id)), !items.isEmpty else {
                discoverProblem = "Steam did not answer"
                if !discovered.isEmpty { status = "Steam did not answer" }
                return
            }
            guard region == self.region else { return }
            discovered = matches.compactMap { match in items[match.id].map { Discover.Found(hit: $0.hit, because: match.because) } }
            self.deck = deck
            discoveredFor = seeds.map(\.id).sorted()
            discoveredAt = .now
            cache?.write(SavedDiscoveries(found: discovered, deck: deck, seeds: discoveredFor, date: discoveredAt), "discoveries")
            if screen == .discover { hitId = shownDiscoveries.first?.id }
        }
    }

    private func askSimilar(to seeds: [Discover.Seed], region: String) async -> [(seed: Discover.Seed, ids: [Int])] {
        let store = StoreAPI(region: region)
        var similar: [Int: [Int]] = [:]
        for start in stride(from: 0, to: seeds.count, by: 3) { // a few at once, the store does not like haste
            await withTaskGroup(of: (Int, [Int]).self) { group in
                for index in start..<min(start + 3, seeds.count) {
                    group.addTask { (index, (try? await store.similar(seeds[index].id)) ?? []) }
                }
                for await (index, found) in group { similar[index] = found }
            }
        }
        return seeds.indices.map { (seeds[$0], similar[$0] ?? []) }
    }

    func open(discovered id: Int) {
        open(hit: id, among: shownDiscoveries.map(\.id))
        cameFrom = [.discover]
    }

    /// Up to eight games like this one that are not in the library.
    func findSimilar(to id: Int) async {
        guard similar[id] == nil else { return }
        if sample {
            similar[id] = SampleData.discoveries.map(\.hit).filter { $0.id != id }
            return
        }
        let region = region
        try? await Task.sleep(for: .milliseconds(300)) // not for every game passed on the way
        if Task.isCancelled { return }
        let ids = (try? await StoreAPI(region: region).similar(id)) ?? []
        let new = ids.filter { !owns($0) }
        let items = new.isEmpty ? [:] : (try? await CatalogAPI(region: region).items(new)) ?? [:]
        guard !Task.isCancelled, region == self.region else { return }
        similar[id] = Array(new.compactMap { items[$0]?.hit }.prefix(8))
    }

    func findReviews(of id: Int) async {
        guard reviews[id] == nil else { return }
        if sample { reviews[id] = SampleData.reviews; return }
        try? await Task.sleep(for: .milliseconds(300)) // not for every game passed on the way
        if Task.isCancelled { return }
        if let found = try? await ReviewsAPI().reviews(of: id) { reviews[id] = found }
    }

    func headers(of hit: StoreHit) -> [URL] {
        let header = URL(string: "https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/\(hit.id)/header.jpg")
        return sample ? [] : [hit.image, header].compactMap { $0 }
    }

    // MARK: games of this Mac

    private func findMacGames() async {
        guard !sample else { return }
        let found = await MacApps.games(added: settings.stringArray(forKey: "addedApps") ?? [], hidden: Set(settings.stringArray(forKey: "hiddenApps") ?? []))
        // Steam puts shortcuts to its games among the apps, those are in the library already
        let known = Set(games.map { $0.name.lowercased() })
        macGames = Self.sorted(found.filter { !known.contains($0.name.lowercased()) })
        if macGame == nil { macId = macGames.first?.id }
        if group == .mac, macGames.isEmpty { group = .games }
    }

    nonisolated static func sorted(_ games: [MacGame]) -> [MacGame] {
        games.sorted {
            let first = $0.lastUsed ?? .distantPast, second = $1.lastUsed ?? .distantPast
            return first == second ? $0.name.localizedStandardCompare($1.name) == .orderedAscending : first > second
        }
    }

    func addMacGames() {
        let chosen = sample ? [] : MacApps.choose()
        guard !chosen.isEmpty else { return }
        settings.set((settings.stringArray(forKey: "addedApps") ?? []).filter { !chosen.contains($0) } + chosen, forKey: "addedApps")
        settings.set((settings.stringArray(forKey: "hiddenApps") ?? []).filter { !chosen.contains($0) }, forKey: "hiddenApps")
        if folded.contains(.mac) { fold(.mac) }
        Task { await findMacGames() }
    }

    /// Only the library forgets it, the app stays on the Mac.
    func remove(_ game: MacGame) {
        macGames.removeAll { $0.id == game.id }
        macId = macGames.first?.id
        status = "\(game.name) left the library"
        go(.library)
        group = .games
        guard !sample else { return }
        settings.set((settings.stringArray(forKey: "addedApps") ?? []).filter { $0 != game.path }, forKey: "addedApps")
        settings.set((settings.stringArray(forKey: "hiddenApps") ?? []) + [game.path], forKey: "hiddenApps")
    }

    func open(mac id: String) {
        macId = id
        group = .mac
        cameFrom = []
        photo = nil
        screen = .mac
        loadMacPage()
    }

    /// Asks Apple once for each start of the app, and only about games that came from the App Store.
    private func loadMacPage() {
        guard !sample, let game = macGame, game.fromAppStore, !askedApple.contains(game.id) else { return }
        guard game.appStoreId != nil || !game.bundle.isEmpty else { return }
        macTask?.cancel()
        macTask = Task {
            try? await Task.sleep(for: .milliseconds(150))
            guard !Task.isCancelled, let answer = try? await AppStoreAPI(region: region).page(game) else { return }
            askedApple.insert(game.id)
            macPages[game.id] = answer
            cache?.write(macPages, "appstore")
        }
    }

    func showInFinder(_ game: MacGame) { if !sample { MacApps.showInFinder(game) } }

    /// Folds a group of the library or opens it again.
    func fold(_ which: CardGroup) {
        if folded.remove(which) == nil { folded.insert(which) }
        if !sample { settings.set(folded.map(\.rawValue).sorted(), forKey: "folded") }
        if folded.contains(group), let open = openGroups.first { group = open }
    }

    // MARK: the store

    private func showHit() {
        guard let hit else { return }
        storeProblem = nil
        showArt(hit.id, other: pages[hit.id]?.header)
        guard !sample, pages[hit.id] == nil else { return }
        detailTask?.cancel()
        detailTask = Task {
            try? await Task.sleep(for: .milliseconds(200))
            if Task.isCancelled { return }
            do {
                let page = try await page(hit.id)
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
        pages = pages.filter { owns($0.key) }
        hits = []
        visited = []
        similar = [:]
        studios = [:]
        Task { await syncWishlist() }
        discoveredAt = .distantPast // the prices are of another country now
    }

    func owns(_ id: Int) -> Bool { games.contains { $0.id == id } }

    // MARK: the panel

    var rows: [PanelRow] {
        let text = query.trimmingCharacters(in: .whitespaces)
        var rows = Search.games(games, text).prefix(text.isEmpty ? 5 : 20).map { game in
            let set = achievements[game.id]
            let count = set.map { $0.total > 0 ? ", \($0.doneCount)/\($0.total)" : "" } ?? ""
            return PanelRow(kind: .game(game), title: game.name, note: "Library" + count)
        }
        rows += macGames.filter { !text.isEmpty && Search.rank($0.name, text) != nil }.map {
            PanelRow(kind: .mac($0), title: $0.name, note: "On this Mac")
        }
        if !text.isEmpty {
            let wished = wishlist.filter { !owns($0.id) && Search.rank($0.name, text) != nil }
            rows += wished.map { PanelRow(kind: .store($0), title: $0.name, note: "Wishlist, " + Format.price($0.price)) }
            let found = hits.filter { hit in !owns(hit.id) && !wished.contains { $0.id == hit.id } }
            rows += found.map { PanelRow(kind: .store($0), title: $0.name, note: "Store, " + Format.price($0.price)) }
        }
        let commands: [PanelRow] = [
            PanelRow(kind: .screen(.library), title: "Open library", note: "⌘1"),
            PanelRow(kind: .screen(.discover), title: "Open discover", note: "⌘2"),
            PanelRow(kind: .screen(.account), title: "Open account", note: "⌘3"),
            PanelRow(kind: .refresh, title: "Sync with Steam", note: "⌘R"),
        ]
        return rows + commands.filter { !text.isEmpty && (Search.rank($0.title, text) ?? 9) < 2 }
    }

    func togglePanel() { panelOpen ? closePanel() : openPanel() }

    func openPanel() {
        guard !connecting, !signingIn, profilePart == nil else { return }
        closeUp = false
        photo = nil
        highlighted = 0 // the last query stays, the panel selects it
        panelOpen = true
    }

    func closePanel() {
        panelOpen = false
        if inStore { showHit() } // the search may have changed the list behind the panel
    }
    func highlight(_ index: Int) { highlighted = index }

    private func queryChanged() {
        highlighted = 0
        searchTask?.cancel()
        let text = query.trimmingCharacters(in: .whitespaces)
        if sample {
            if !text.isEmpty { hits = SampleData.hits(text) + (screen == .page ? [hit].compactMap { $0 } : []) }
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
            if let found {
                // the page that is open stays, also when the new search does not have it
                let open = screen == .page ? hit : nil
                hits = found + (open.map { page in found.contains { $0.id == page.id } ? [] : [page] } ?? [])
            }
            try? await Task.sleep(for: .milliseconds(300)) // the first ones are there, the rest is only for who waits
            if Task.isCancelled { return }
            let ids = (try? await store.searchAll(text)) ?? []
            let new = ids.filter { id in !hits.contains { $0.id == id } }
            let items = new.isEmpty ? [:] : (try? await CatalogAPI(region: store.region).items(new)) ?? [:]
            if Task.isCancelled { return }
            hits += new.compactMap { items[$0]?.hit }
            searching = false
        }
    }

    func choose(_ row: PanelRow) {
        let found = rows.compactMap { row -> Int? in if case .store(let hit) = row.kind { hit.id } else { nil } }
        panelOpen = false
        switch row.kind {
        case .game(let game): open(game: game.id)
        case .mac(let game): open(mac: game.id)
        case .store(let hit): open(hit: hit.id, among: found)
        case .screen(let screen): go(screen)
        case .refresh: Task { await refresh() }
        }
    }

    // MARK: moving around

    func open(game id: Int) {
        gameId = id
        group = .games
        cameFrom = []
        screen = .game
        showGame()
    }

    /// Without other games beside it, the page is one of the wishlist, or stands alone.
    func open(hit id: Int, among others: [Int]? = nil) {
        hitId = id
        among = others ?? (wishes(id) ? wishlist.map(\.id) : [id])
        group = wishes(id) ? .wishes : .games
        cameFrom = []
        photo = nil
        screen = .page
        showHit()
    }

    /// Opens an addition or a similar game from the page of a game; Esc leads back to that page.
    func open(from hit: StoreHit, among others: [StoreHit]) {
        let from = here, before = cameFrom
        visited += ([hit] + others).filter { new in !visited.contains { $0.id == new.id } }
        open(hit: hit.id, among: others.map(\.id))
        cameFrom = from.map { before + [$0] } ?? []
    }

    /// What Esc has to lead back to from the next page.
    private var here: Place? {
        switch screen {
        case .game: gameId.map { .game($0) }
        case .studio: studioKey.map { .studio($0) }
        case .discover: Place.discover
        default: hitId.map { .page($0, among: among) }
        }
    }

    func open(studio key: Studio.Key) {
        let from = here, before = cameFrom
        show(studio: key)
        cameFrom = from.map { before + [$0] } ?? []
    }

    private func show(studio key: Studio.Key) {
        photo = nil
        studioKey = key
        studioProblem = nil
        screen = .studio
        chooseInStudio()
        guard studios[key]?.complete != true, studioLoading != key else { return }
        if sample {
            studios[key] = SampleData.studio
            return chooseInStudio()
        }
        studioTask?.cancel()
        studioLoading = key
        let store = StoreAPI(region: region)
        studioTask = Task {
            defer { if studioLoading == key, !Task.isCancelled { studioLoading = nil } }
            do {
                let known: Studio.Key
                if key.kind == .followed { known = Studio.Key(kind: try await store.kind(of: key.name), name: key.name) } else { known = key }
                async let about = store.studio(known)
                var (ids, total) = try await store.games(of: known, from: 0)
                var studio = await about, seen: Set<Int> = [], start = 0
                studio.kind = known.kind
                studio.total = total
                while true { // the first hundred is shown at once, the others follow
                    let new = ids.filter { seen.insert($0).inserted }
                    let items = try await CatalogAPI(region: store.region).items(new)
                    guard !Task.isCancelled, store.region == region else { return }
                    studio.games += new.compactMap { items[$0]?.hit }
                    start += 100
                    studio.complete = start >= total || ids.isEmpty
                    studios[key] = studio
                    chooseInStudio()
                    if studio.complete { return }
                    try await Task.sleep(for: .milliseconds(300)) // the store does not like haste
                    (ids, total) = try await store.games(of: known, from: start)
                }
            } catch {
                if Task.isCancelled { return }
                // what has come stays, and is asked for again the next time
                if studios[key] == nil { studioProblem = "The page of the studio did not load. Go back and open it again." }
            }
        }
    }

    private func chooseInStudio() {
        guard screen == .studio else { return }
        if studioGames.contains(where: { $0.id == hitId }), art != nil { return } // more games came, the chosen one stays
        if !studioGames.contains(where: { $0.id == hitId }) { hitId = studioGames.first?.id }
        showHit()
    }

    /// The name on the button that leads back.
    var backTitle: String {
        switch cameFrom.last {
        case .game(let id): games.first { $0.id == id }?.name ?? "Library"
        case .page(let id, _): storeCards.first { $0.id == id }?.name ?? "Library"
        case .discover: "Discover"
        case .studio(let key): key.name
        case nil: "Library"
        }
    }

    func leavePage() {
        guard let place = cameFrom.popLast() else { return go(.library) }
        let rest = cameFrom
        photo = nil
        switch place {
        case .game(let id): open(game: id)
        case .page(let id, let others): open(hit: id, among: others)
        case .discover: return go(.discover)
        case .studio(let key): show(studio: key)
        }
        cameFrom = rest
    }

    func openAchievements() {
        guard gameId != nil else { return }
        achievementId = shownAchievements.first?.id
        screen = .achievements
        showGame()
    }

    /// Shows one achievement up close, the way Steam describes it.
    func open(achievement id: String) {
        achievementId = id
        closeUp = true
    }

    func closeAchievement() { closeUp = false }

    var photos: [StorePage.Photo] {
        switch screen {
        case .page: hitId.flatMap { pages[$0]?.photos } ?? []
        case .mac: macId.flatMap { macPages[$0]?.photos } ?? []
        default: []
        }
    }
    func open(photo index: Int) { if photos.indices.contains(index) { photo = index } }
    func closePhoto() { photo = nil }

    func go(_ next: Screen) {
        panelOpen = false
        closeUp = false
        photo = nil
        cameFrom = []
        screen = next
        if next == .discover {
            discover()
            if !shownDiscoveries.contains(where: { $0.id == hitId }) { hitId = shownDiscoveries.first?.id }
        }
        if inStore {
            showHit()
        } else {
            showGame()
        }
    }

    private func back() {
        if closeUp { return closeAchievement() }
        if photo != nil { return closePhoto() }
        switch screen {
        case .achievements: go(.game)
        case .page, .studio: leavePage()
        case .game, .mac, .discover, .account: go(.library)
        case .library: break
        }
    }

    func move(_ direction: Direction) {
        if panelOpen {
            guard direction == .up || direction == .down else { return }
            highlighted = min(max(highlighted + (direction == .up ? -1 : 1), 0), max(rows.count - 1, 0))
            return
        }
        // up and down lead only through things that lie in rows; an open game, photo or achievement has just a next one
        let single = closeUp || photo != nil || screen == .game || screen == .page || screen == .mac
        if single, direction == .up || direction == .down { return }
        if let photo {
            self.photo = CardGrid.next(from: photo, count: photos.count, columns: 1, direction) ?? photo
            return
        }
        func next<ID: Equatable>(_ ids: [ID], from id: ID?, across: Int = 1) -> ID? {
            guard let id, let index = ids.firstIndex(of: id) else { return ids.first }
            return CardGrid.next(from: index, count: ids.count, columns: across, direction).map { ids[$0] }
        }
        if closeUp || screen == .achievements {
            if let id = next(shownAchievements.map(\.id), from: achievementId, across: closeUp ? 1 : columns[.achievements] ?? 1) { achievementId = id }
        } else if screen == .library {
            moveInLibrary(direction)
        } else if screen == .discover {
            if let id = next(shownDiscoveries.map(\.id), from: hitId, across: columns[.discover] ?? 1) { hitId = id; showHit() }
        } else if screen == .studio {
            if let id = next(studioGames.map(\.id), from: hitId, across: columns[.studio] ?? 1) { hitId = id; showHit() }
        } else if screen == .page {
            let known = Set(storeCards.map(\.id))
            if let id = next(among.filter(known.contains), from: hitId) { hitId = id; showHit() }
        } else if screen == .mac {
            if let id = next(macGames.map(\.id), from: macId) { macId = id; loadMacPage() }
        } else if screen != .account {
            if let id = next(games.map(\.id), from: gameId) { gameId = id; showGame() }
        }
    }

    /// Groups that have cards to walk through.
    private var openGroups: [CardGroup] {
        [CardGroup.games, .mac, .wishes].filter { !folded.contains($0) && count($0) > 0 }
    }

    private func count(_ group: CardGroup) -> Int {
        switch group {
        case .games: games.count
        case .mac: macGames.count
        case .wishes: wishlist.count
        case .achievements, .discover, .studio: 0
        }
    }

    private var chosenIndex: Int? {
        switch group {
        case .games: games.firstIndex { $0.id == gameId }
        case .mac: macGames.firstIndex { $0.id == macId }
        case .wishes: wishlist.firstIndex { $0.id == hitId }
        case .achievements, .discover, .studio: nil
        }
    }

    private func choose(_ index: Int, in next: CardGroup) {
        group = next
        switch next {
        case .games: gameId = games[index].id; showGame()
        case .mac: macId = macGames[index].id
        case .wishes: hitId = wishlist[index].id; showHit()
        case .achievements, .discover, .studio: break
        }
    }

    /// The groups lie one below the other, and the arrows go from one to the next.
    private func moveInLibrary(_ direction: Direction) {
        let groups = openGroups
        guard let place = groups.firstIndex(of: group), let index = chosenIndex else {
            if let first = groups.first { choose(0, in: first) }
            return
        }
        let across = max(columns[group] ?? 1, 1), column = index % across
        if let next = CardGrid.next(from: index, count: count(group), columns: across, direction) { return choose(next, in: group) }
        // the cards of another group have another width: the one closest to the same place
        if direction == .down || direction == .right, place + 1 < groups.count {
            let below = groups[place + 1], wide = max(columns[below] ?? 1, 1)
            choose(direction == .right ? 0 : min(column * wide / across, count(below) - 1), in: below)
        } else if direction == .up || direction == .left, place > 0 {
            let above = groups[place - 1], wide = max(columns[above] ?? 1, 1), last = count(above) - 1
            choose(direction == .left ? last : min(last / wide * wide + column * wide / across, last), in: above)
        }
    }

    /// Returns false when the key is not for the app, so that it goes on to the text field or the system.
    func handle(_ shortcut: Shortcut) -> Bool {
        if profilePart != nil {
            if shortcut == .back { closeProfile(); return true }
            return false
        }
        if signingIn {
            if shortcut == .back { cancelSignIn(); return true }
            return false
        }
        if connecting {
            if shortcut == .back, connected || sample { connecting = false; return true }
            return false
        }
        if shortcut == .sidebar { sidebarShown.toggle(); return true }
        if panelOpen { return handleInPanel(shortcut) }
        switch shortcut {
        case .panel: openPanel()
        case .library: go(.library)
        case .discover: go(.discover)
        case .account: go(.account)
        case .up: move(.up)
        case .down: move(.down)
        case .left: move(.left)
        case .right: move(.right)
        case .refresh: if screen == .discover { discover(again: true) } else { Task { await refresh() } }
        case .back: back()
        case .play: mainAction()
        case .open:
            if closeUp { return true }
            switch screen {
            case .library:
                switch group {
                case .wishes: if let hitId { open(hit: hitId) }
                case .mac: if let macId { open(mac: macId) }
                default: if let gameId { open(game: gameId) }
                }
            case .game: openAchievements()
            case .achievements: if let achievementId { open(achievement: achievementId) }
            case .page, .mac: if photo == nil { open(photo: 0) }
            case .discover: if let hitId, shownDiscoveries.contains(where: { $0.id == hitId }) { open(discovered: hitId) }
            case .studio: if let hit, studioGames.contains(where: { $0.id == hit.id }) { open(from: hit, among: studioGames) }
            case .account: return false
            }
        case .achievements:
            guard group == .games, screen == .library || screen == .game else { return false }
            closeUp = false
            openAchievements()
        case .wish:
            guard inStore, let hit else { return false }
            toggleWish(hit)
        case .sidebar: break // done above
        }
        return true
    }

    private func handleInPanel(_ shortcut: Shortcut) -> Bool {
        let chosen = rows.indices.contains(highlighted) ? rows[highlighted] : nil
        switch shortcut {
        case .panel, .back: closePanel()
        case .library: go(.library)
        case .discover: go(.discover)
        case .account: go(.account)
        case .up: move(.up)
        case .down: move(.down)
        case .refresh: Task { await refresh() }
        case .open: if let chosen { choose(chosen) }
        case .play:
            guard let chosen else { break }
            choose(chosen)
            switch chosen.kind {
            case .game, .mac: mainAction()
            default: break
            }
        case .achievements: // ⌥↩ does the second most wanted thing
            switch chosen?.kind {
            case .game(let game):
                panelOpen = false
                gameId = game.id
                openAchievements()
            case .store(let hit): toggleWish(hit)
            default: break
            }
        case .left, .right, .wish, .sidebar: return false
        }
        return true
    }

    // MARK: the wishlist

    func wishes(_ id: Int) -> Bool { wishlist.contains { $0.id == id } }

    func toggleWish(_ hit: StoreHit) {
        guard !owns(hit.id) else { status = "\(hit.name) is already yours"; return }
        guard sample || signedIn else {
            signIn()
            wishAfterSignIn = hit.id
            return
        }
        let add = !wishes(hit.id), before = wishlist
        if !add, !hits.contains(where: { $0.id == hit.id }) {
            if screen == .page {
                hits.append(hit) // its page stays open
            } else if screen == .library, hitId == hit.id { // its card goes away, the next one is chosen
                let ids = wishlist.map(\.id), index = ids.firstIndex(of: hit.id) ?? 0
                hitId = index + 1 < ids.count ? ids[index + 1] : ids.dropLast().last
                group = hitId == nil ? .games : .wishes
            }
        }
        if add { wishlist.insert(hit, at: 0) } else { wishlist.removeAll { $0.id == hit.id } }
        status = add ? "\(hit.name) is in the wishlist" : "\(hit.name) left the wishlist"
        guard !sample else { return }
        let ours = add ? pages[hit.id]?.free ?? (hit.price?.final == 0) : kept.contains { $0.id == hit.id }
        if ours {
            kept.removeAll { $0.id == hit.id }
            if add { kept.append(hit) }
            cache?.write(kept, "kept")
            cache?.write(wishlist, "wishlist")
        }
        Task {
            do {
                try await session.change(hit.id, add: add)
                cache?.write(wishlist, "wishlist")
            } catch {
                if ours, error as? APIError != .signedOut {
                    if add { status = "\(hit.name) is saved in this app, Steam did not take it" }
                    return
                }
                wishlist = before
                if error as? APIError == .signedOut {
                    signedIn = false
                    signIn()
                    wishAfterSignIn = hit.id
                } else {
                    status = "The wishlist did not change. " + Self.explain(error)
                }
            }
        }
    }

    private func syncWishlist() async {
        guard let account = api?.steamId else { return }
        signedIn = await session.remembered()
        let catalog = CatalogAPI(region: region)
        var ids: [Int] = []
        var sure = false // an empty public list may also mean a private one
        if signedIn {
            do {
                ids = try await session.wishlist()
                sure = true
                if let numbers = session.followed { Task { await loadFollowed(numbers) } }
            } catch {
                if error as? APIError == .signedOut { signedIn = false }
            }
        }
        if !sure { ids = (try? await catalog.wishlist(account)) ?? [] }
        guard sure || !ids.isEmpty else { return }
        ids = Self.wished(steam: ids, kept: kept.map(\.id)).filter { !owns($0) }
        let found = (try? await catalog.items(ids)) ?? [:]
        let known = Dictionary((wishlist + kept).map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        var all: [StoreHit] = [], asked = 0
        for id in ids {
            if let hit = found[id]?.hit ?? known[id] {
                all.append(hit)
            } else if asked < 20 { // one by one is slow, so only a few
                asked += 1
                if let page = try? await StoreAPI(region: region).page(id) {
                    all.append(StoreHit(id: id, name: page.name, price: page.price, image: page.header, mac: page.platforms.mac))
                }
            }
        }
        wishlist = Self.sorted(all)
        cache?.write(wishlist, "wishlist")
        if onWishes, hit == nil { group = .games }
    }

    private func loadFollowed(_ ids: [Int]) async {
        let known = Dictionary(followed.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        var all = ids.compactMap { known[$0] }
        followed = all
        let store = StoreAPI(region: region)
        for id in ids where known[id] == nil { // one after another: the names are kept, so it happens once
            guard signedIn else { return }
            if let studio = await store.followed(id) { all.append(studio) }
        }
        followed = all.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        cache?.write(followed, "followed")
    }

    nonisolated static func wished(steam: [Int], kept: [Int]) -> [Int] { steam + kept.filter { !steam.contains($0) } }

    /// The biggest discounts first, then by name.
    nonisolated static func sorted(_ wishes: [StoreHit]) -> [StoreHit] {
        wishes.sorted {
            let first = Format.discount($0.price), second = Format.discount($1.price)
            return first == second ? $0.name.localizedStandardCompare($1.name) == .orderedAscending : first > second
        }
    }

    private func loadCovers() async {
        let ids = games.map(\.id).filter { covers[$0] == nil }
        guard !ids.isEmpty, let found = try? await CatalogAPI(region: region).items(ids) else { return }
        for (id, item) in found { if let cover = item.cover { covers[id] = cover } }
        cache?.write(covers, "covers")
    }

    // MARK: signing in to the store

    func signIn() {
        guard !sample else { return }
        panelOpen = false
        signInProblem = nil
        signingIn = true
        session.openPage()
    }

    func cancelSignIn() {
        signingIn = false
        wishAfterSignIn = nil
        session.closePage()
    }

    func signOut() {
        signedIn = false
        followed = []
        cache?.write(followed, "followed")
        Task { await session.signOut() }
    }

    private func finishSignIn(_ account: String) {
        guard signingIn else { return }
        guard account == api?.steamId else {
            signInProblem = "This is not the account of your library. Sign in with that one."
            Task {
                await session.signOut()
                if signingIn { session.openPage() }
            }
            return
        }
        signingIn = false
        signedIn = true
        session.closePage()
        let waiting = wishAfterSignIn
        wishAfterSignIn = nil
        Task {
            let hit = storeCards.first { $0.id == waiting }
            await syncWishlist()
            if let hit, !wishes(hit.id) { toggleWish(hit) }
        }
    }

    // MARK: the name and the picture

    func editProfile(_ part: ProfilePage.Part = .info) {
        guard !sample, let account = api?.steamId, part != profilePart else { return }
        panelOpen = false
        profilePart = part
        Task {
            let remembered = await session.remembered()
            if profilePart == part { profilePage.open(part, of: account, remembered: remembered) }
        }
    }

    func closeProfile() {
        profilePart = nil
        profilePage.close()
        Task {
            await loadProfile()
            try? await Task.sleep(for: .seconds(6)) // Steam may give the old one for a moment
            await loadProfile()
        }
    }

    private func loadProfile() async {
        guard let api, let new = try? await api.profile(), new.id == self.api?.steamId else { return }
        profile = new
        cache?.write(new, "profile")
    }

    // MARK: asking Steam

    var actionTitle: String {
        if inStore { return hitId.map(owns) == true ? "Show in library" : "Buy in Steam" }
        return gameId.map(installed.contains) == true ? "Play" : "Install"
    }

    /// The one big button: play or install in the library, buy in the store.
    func mainAction() {
        switch screen {
        case .library where group == .mac, .mac:
            guard let macGame else { return }
            status = "Starting \(macGame.name)"
            used += 1
            if !sample { Task { if await !MacApps.open(macGame) { status = "\(macGame.name) did not start" } } }
        case .library where group == .games, .game, .achievements:
            guard let game else { return }
            let ready = installed.contains(game.id)
            if ready { play(game.id, game.name) } else { ask(.install(game.id), saying: "Installing \(game.name) in Steam") }
        case .library, .page, .discover, .studio:
            guard let hit else { return }
            if owns(hit.id) { open(game: hit.id) } else { ask(.store(hit.id), saying: "Opening \(hit.name) in Steam") }
        case .account: break
        }
    }

    func hasDemo(_ id: Int) -> Bool { installed.contains(id) }

    /// Steam installs a demo like a game, and then it can be played from here.
    func openDemo(of page: StorePage) {
        guard let demo = page.demo else { return }
        let ready = hasDemo(demo)
        if ready { play(demo, "the demo of " + page.name) } else { ask(.install(demo), saying: "Installing the demo of \(page.name) in Steam") }
    }

    /// Without Steam when that is wanted and possible. A game that ends at once needs Steam after all.
    private func play(_ id: Int, _ name: String) {
        guard directPlay, !sample else { return ask(.play(id), saying: "Starting \(name)") }
        status = "Starting \(name)"
        used += 1
        Task {
            let app = await Task.detached { SteamClient.app(of: id) }.value
            if let app, await SteamClient.open(app, id: id) { return }
            ask(.play(id), saying: "\(name) starts through Steam")
        }
    }

    func openAchievementsInSteam() {
        guard let game, let account = api?.steamId else { return }
        ask(.achievements(game.id, account: account), saying: "Opening the achievements in Steam")
    }

    func openSteamAccount() { ask(.account, saying: "Opening the settings of Steam") }

    private func ask(_ request: SteamClient.Request, saying text: String) {
        status = text
        used += 1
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
        case .signedOut: "Sign in to Steam first."
        case nil: error is URLError ? "No connection. Showing what was saved." : "Steam sent something unexpected."
        }
    }
}
