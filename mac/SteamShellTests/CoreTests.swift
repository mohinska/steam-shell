import XCTest
@testable import SteamShell

final class CoreTests: XCTestCase {
    private func data(_ text: String) -> Data { Data(text.utf8) }

    // MARK: answers of Steam

    func testLibraryIsReadAndSortedByLastPlayed() throws {
        let games = try SteamAPI.readGames(data("""
        {"response":{"game_count":3,"games":[
          {"appid":10,"name":"Old","playtime_forever":5,"img_icon_url":"abc","rtime_last_played":1600000000},
          {"appid":20,"name":"New","playtime_forever":61,"img_icon_url":"","rtime_last_played":1700000000},
          {"appid":30,"name":"Never","playtime_forever":0}]}}
        """))
        XCTAssertEqual(games.map(\.name), ["New", "Old", "Never"])
        XCTAssertNil(games[0].iconURL)
        XCTAssertNil(games[2].lastPlayed)
        XCTAssertEqual(games[1].iconURL?.lastPathComponent, "abc.jpg")
    }

    func testEmptyAnswerMeansHiddenGames() {
        XCTAssertThrowsError(try SteamAPI.readGames(data(#"{"response":{}}"#))) { XCTAssertEqual($0 as? APIError, .hidden) }
    }

    func testAchievementsWithPicturesAndShares() throws {
        var set = try SteamAPI.readAchievements(data("""
        {"playerstats":{"steamID":"1","gameName":"G","success":true,"achievements":[
          {"apiname":"A","achieved":1,"unlocktime":1700000000,"name":"First","description":"Do it"},
          {"apiname":"B","achieved":0,"unlocktime":0,"name":"","description":""},
          {"apiname":"C","achieved":0,"unlocktime":0,"name":"Third"}]}}
        """))
        XCTAssertFalse(set.complete)
        SteamAPI.addSchema(data("""
        {"game":{"availableGameStats":{"achievements":[
          {"name":"A","displayName":"First","icon":"https://x.y/a.jpg","icongray":"https://x.y/a2.jpg"},
          {"name":"B","displayName":"Second","hidden":1}]}}}
        """), to: &set)
        SteamAPI.addShares(data("""
        {"achievementpercentages":{"achievements":[{"name":"B","percent":"12.5"},{"name":"C","percent":40}]}}
        """), to: &set)
        XCTAssertEqual(set.items.map(\.name), ["First", "Second", "Third"])
        XCTAssertEqual(set.items[0].icon?.lastPathComponent, "a.jpg")
        XCTAssertEqual([set.doneCount, set.total], [1, 3])
        XCTAssertEqual(set.latest?.id, "A")
        XCTAssertEqual(set.left.map(\.id), ["C", "B"], "what most players have comes first")
    }

    func testGameWithoutAchievements() throws {
        let set = try SteamAPI.readAchievements(data(#"{"playerstats":{"success":true}}"#))
        XCTAssertTrue(set.complete)
        XCTAssertEqual(set.total, 0)
    }

    func testNewCountsKeepOldPictures() {
        func item(_ done: Bool, _ share: Double?) -> Achievement { Achievement(id: "A", name: "A", detail: "", done: done, share: share) }
        let old = AchievementSet(items: [item(false, 30)], fetched: .distantPast, complete: true)
        let new = AchievementSet(items: [item(true, nil)], fetched: .now, complete: false)
        let merged = AppModel.merge(new: new, old: old)
        XCTAssertTrue(merged.complete)
        XCTAssertEqual(merged.items[0].share, 30)
        XCTAssertTrue(merged.items[0].done)
    }

    func testStoreSearch() throws {
        let hits = try StoreAPI.readHits(data("""
        {"total":2,"items":[
          {"type":"app","name":"Undertale","id":391540,"price":{"currency":"UAH","initial":16900,"final":3300},
           "tiny_image":"https://x.y/c.jpg","platforms":{"windows":true,"mac":true,"linux":true}},
          {"type":"app","name":"Free one","id":5,"platforms":{"windows":true,"mac":false}}]}
        """))
        XCTAssertEqual(Format.price(hits[0].price), "33 ₴")
        XCTAssertTrue(hits[0].mac)
        XCTAssertNil(hits[1].price)
    }

    func testStorePage() throws {
        let page = try StoreAPI.readPage(data("""
        {"7":{"success":true,"data":{"name":"N","short_description":"You &amp; <b>me</b> &quot;now&quot;","header_image":"https://x.y/h.jpg",
         "price_overview":{"currency":"UAH","initial":100,"final":100,"discount_percent":0},"platforms":{"mac":false},
         "genres":[{"id":"1","description":"Indie"}],"screenshots":[{"id":0,"path_thumbnail":"https://x.y/s.jpg","path_full":"z"}],
         "release_date":{"coming_soon":false,"date":"15 Sep, 2015"}}}}
        """), id: 7)
        XCTAssertEqual(page.about, "You & me \"now\"")
        XCTAssertEqual(page.genres, ["Indie"])
        XCTAssertEqual(page.screenshots.count, 1)
        XCTAssertThrowsError(try StoreAPI.readPage(data(#"{"7":{"success":false}}"#), id: 7))
    }

    // MARK: files of Steam

    func testSignedInAccount() {
        let account = SteamClient.readAccount("""
        "users"
        {
            "76561190000000001" { "AccountName" "a" "PersonaName" "Older" "MostRecent" "0" }
            // a comment
            "76561190000000002"
            {
                "PersonaName"   "Say \\"hi\\""
                "MostRecent"    "1"
            }
        }
        """)
        XCTAssertEqual(account, SteamClient.Account(id: "76561190000000002", name: "Say \"hi\""))
    }

    func testInstalledGames() throws {
        let home = URL.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: home) }
        let other = home.appending(path: "disk")
        for folder in [home, other] {
            try FileManager.default.createDirectory(at: folder.appending(path: "steamapps"), withIntermediateDirectories: true)
        }
        try data("\"libraryfolders\" { \"0\" { \"path\" \"\(other.path())\" } }").write(to: home.appending(path: "steamapps/libraryfolders.vdf"))
        try data("").write(to: home.appending(path: "steamapps/appmanifest_10.acf"))
        try data("").write(to: other.appending(path: "steamapps/appmanifest_20.acf"))
        XCTAssertEqual(SteamClient.installed(home: home), [10, 20])
    }

    func testAccountText() {
        XCTAssertEqual(AppModel.readAccount(" 76561190000000002 "), .number("76561190000000002"))
        XCTAssertEqual(AppModel.readAccount("https://steamcommunity.com/profiles/76561190000000002/"), .number("76561190000000002"))
        XCTAssertEqual(AppModel.readAccount("https://steamcommunity.com/id/some_name/"), .name("some_name"))
        XCTAssertEqual(AppModel.readAccount("some_name"), .name("some_name"))
        XCTAssertNil(AppModel.readAccount(""))
        XCTAssertNil(AppModel.readAccount("two words"))
    }

    // MARK: the keyboard

    func testKeysOfTheMainWindow() {
        typealias Press = Shortcut.Press
        XCTAssertEqual(Shortcut.of(Press(key: 40, command: true)), .panel)
        XCTAssertEqual(Shortcut.of(Press(key: 40)), .up)
        XCTAssertEqual(Shortcut.of(Press(key: 38)), .down)
        XCTAssertEqual(Shortcut.of(Press(key: 0)), .achievements)
        XCTAssertEqual(Shortcut.of(Press(key: 36, command: true)), .play)
        XCTAssertEqual(Shortcut.of(Press(key: 19, command: true)), .store)
        XCTAssertNil(Shortcut.of(Press(key: 12, command: true)), "⌘Q belongs to macOS")
    }

    func testTypingIsNotCaught() {
        XCTAssertNil(Shortcut.of(.init(key: 38, typing: true)))
        XCTAssertNil(Shortcut.of(.init(key: 0, typing: true, panelOpen: true)))
        XCTAssertEqual(Shortcut.of(.init(key: 125, typing: true, panelOpen: true)), .down)
        XCTAssertEqual(Shortcut.of(.init(key: 36, typing: true, panelOpen: true)), .open)
        XCTAssertEqual(Shortcut.of(.init(key: 36, option: true, typing: true, panelOpen: true)), .achievements)
        XCTAssertEqual(Shortcut.of(.init(key: 53, typing: true, panelOpen: true)), .back)
    }

    func testNeighbour() {
        XCTAssertEqual(AppModel.neighbour(of: 1, in: [1, 2, 3], 1), 2)
        XCTAssertNil(AppModel.neighbour(of: 3, in: [1, 2, 3], 1))
        XCTAssertEqual(AppModel.neighbour(of: nil, in: [1, 2], 1), 1)
        XCTAssertNil(AppModel.neighbour(of: nil, in: [], 1))
    }

    @MainActor
    func testAWalkWithTheKeyboard() async {
        let model = AppModel()
        model.startSample()
        XCTAssertEqual(model.game?.name, "Night Mail")
        XCTAssertTrue(model.handle(.down))
        XCTAssertEqual(model.game?.name, "Depth 400")
        XCTAssertTrue(model.handle(.achievements))
        XCTAssertEqual(model.screen, .achievements)
        XCTAssertTrue(model.handle(.back))
        XCTAssertEqual(model.screen, .library)

        XCTAssertTrue(model.handle(.panel))
        model.query = "moth"
        XCTAssertEqual(model.rows.map(\.title), ["Moth Season", "Moth and Lamp"])
        XCTAssertTrue(model.handle(.down))
        XCTAssertTrue(model.handle(.open))
        XCTAssertEqual(model.screen, .store)
        XCTAssertEqual(model.hit?.name, "Moth and Lamp")
        XCTAssertFalse(model.panelOpen)
        XCTAssertEqual(model.actionTitle, "Buy in Steam")

        XCTAssertTrue(model.handle(.panel))
        model.query = "low"
        XCTAssertTrue(model.handle(.play))
        XCTAssertEqual(model.status, "Starting Low Moon")
    }

    // MARK: texts, search, dots

    func testFormat() {
        XCTAssertEqual(Format.price(12345, "UAH"), "123.45 ₴")
        XCTAssertEqual(Format.price(905, "USD"), "$9.05")
        XCTAssertEqual(Format.price(nil, free: true), "Free")
        XCTAssertEqual(Format.hours(2480), "41:20")
        XCTAssertEqual(Format.hours(5), "0:05")
        XCTAssertEqual(Format.share(2.34), "2.3%")
        XCTAssertEqual(Format.played(nil), "Not played yet")
        XCTAssertEqual(Format.played(Date(timeIntervalSince1970: 0), now: Date(timeIntervalSince1970: 3 * 86400)), "Played 3 days ago")
    }

    func testSearchOrder() {
        XCTAssertEqual(Search.rank("Night Mail", "nig"), 0)
        XCTAssertEqual(Search.rank("Night Mail", "mail"), 1)
        XCTAssertEqual(Search.rank("No Man's Sky", "nms"), 2)
        XCTAssertEqual(Search.rank("Undertale", "tale"), 3)
        XCTAssertNil(Search.rank("Undertale", "xyz"))
    }

    func testDots() {
        XCTAssertEqual(DotFont.dots("1:0").width, 5 + 1 + 1 + 1 + 5)
        let scene = DotImage.scene(seed: 8)
        XCTAssertEqual(scene.values.count, scene.cols * scene.rows)
        XCTAssertEqual(scene, DotImage.scene(seed: 8))
        let photo = DotImage.photo(cols: 2, rows: 2, gray: [10, 10, 200, 200])
        XCTAssertEqual(photo.values, [0, 0, 1, 1])
        XCTAssertTrue(Sprite.all.allSatisfy { $0.count == 12 && $0.allSatisfy { $0.count == 12 } })
    }

    func testCacheKeepsWhatWasSaved() throws {
        let root = URL.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let cache = DiskCache(account: "123", root: root)
        XCTAssertNil(cache.read([Game].self, "games"))
        let games = SampleData.games(now: Date(timeIntervalSince1970: 1_700_000_000))
        cache.write(games, "games")
        XCTAssertEqual(cache.read([Game].self, "games"), games)
    }
}
