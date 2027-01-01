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

    func testReviews() throws {
        let found = try ReviewsAPI.read(data(#"""
        {"response":{"query_summary":{"num_reviews":2,"review_score":8,"review_score_desc":"Very Positive","total_positive":92,"total_negative":8,"total_reviews":100},
          "reviews":[{"recommendationid":"77","author":{"steamid":"1","playtime_at_review":120,"playtime_forever":900},"review":"[b]Good[/b]\n\n\n\n[spoiler]the end[/spoiler]",
            "timestamp_created":1700000000,"voted_up":true,"votes_up":5},
           {"recommendationid":"78","author":{"playtime_forever":60},"review":"  ","voted_up":false}]}}
        """#))
        XCTAssertEqual(found.summary, .init(verdict: "Very Positive", positive: 92, total: 100))
        XCTAssertEqual(found.summary?.share, 92)
        XCTAssertEqual(found.list.map(\.id), ["77"], "an empty one says nothing")
        XCTAssertEqual(found.list.first?.text, "Good\n\n(spoiler)")
        XCTAssertEqual(found.list.first?.played, 120)
        XCTAssertNil(try ReviewsAPI.read(data(#"{"response":{}}"#)).summary)
    }

    func testWhatAStudioSays() throws {
        let page = """
        <head><meta property="og:title" content="Steam Developer: House"><meta property="og:description" content="We &amp; geese"><meta property="og:image" content="https://a.steamstatic.com/x.jpg"></head>
        <a href="https://store.steampowered.com/app/7">Game</a><a class="x" href="https://steamcommunity.com/linkfilter/?u=https%3A%2F%2Fhouse.example%2F">Site</a>
        <a href="https://www.youtube.com/house">Videos</a><a href="https://www.youtube.com/house">Again</a><div id="footer"><a href="https://twitter.com/steam">Steam</a></div>
        """
        let studio = try XCTUnwrap(Studio.read(page))
        XCTAssertEqual(studio.about, "We & geese")
        XCTAssertEqual(studio.links.map(\.name), ["house.example", "YouTube"])
        XCTAssertNil(Studio.read(#"<meta property="og:title" content="Steam Search">"#), "it has no page of its own")
    }

    @MainActor
    func testStudiosThatAreFollowed() throws {
        XCTAssertEqual(SteamSession.readFollowed(data(#"{"rgWishlist":[],"rgCreatorsFollowed":[6638525]}"#)), [6638525])
        XCTAssertNil(SteamSession.readFollowed(data("{}")))
        XCTAssertEqual(Followed.address(6638525).absoluteString, "https://steamcommunity.com/gid/103582791436159933/memberslistxml/?xml=1")
        let xml = "<memberList><groupDetails><groupName><![CDATA[Some House]]></groupName><avatarFull><![CDATA[https://a.example/x.jpg]]></avatarFull></groupDetails></memberList>"
        XCTAssertEqual(Followed.read(xml, id: 5), Followed(id: 5, name: "Some House", picture: URL(string: "https://a.example/x.jpg")))
        XCTAssertNil(Followed.read("<html>", id: 5))
        XCTAssertNil(Maker.followed.page("House"))
    }

    @MainActor
    func testTheWayThroughAStudio() {
        let model = AppModel()
        model.startSample()
        model.open(game: 9)
        model.open(studio: .init(kind: .developer, name: "Sample Studio"))
        XCTAssertEqual(model.screen, .studio)
        XCTAssertEqual(model.hitId, SampleData.studio.games.first?.id)
        XCTAssertTrue(model.handle(.right))
        XCTAssertEqual(model.hitId, SampleData.studio.games[1].id)
        XCTAssertTrue(model.handle(.open))
        XCTAssertEqual(model.screen, .page)
        XCTAssertEqual(model.backTitle, "Sample Studio")
        XCTAssertTrue(model.handle(.back))
        XCTAssertEqual(model.screen, .studio)
        XCTAssertTrue(model.handle(.back))
        XCTAssertEqual(model.screen, .game)
        XCTAssertEqual(model.gameId, 9)
    }

    func testPagesOfStudios() {
        XCTAssertEqual(Maker.developer.page("House House")?.absoluteString, "https://store.steampowered.com/developer/House%20House")
        XCTAssertNil(Maker.publisher.page(""))
    }

    func testTheWholeSearchOfTheStore() throws {
        let (ids, total) = try StoreAPI.readAll(data(#"{"success":1,"results_html":"<a data-ds-appid=\"400\"></a><a data-ds-appid=\"620\"></a><a data-ds-appid=\"400\"></a>","total_count":2}"#))
        XCTAssertEqual(ids, [400, 620])
        XCTAssertEqual(total, 2)
        XCTAssertThrowsError(try StoreAPI.readAll(data("<html>")))
    }

    func testLinksOfAGame() throws {
        let links = try CatalogAPI.readLinks(data("""
        {"response":{"store_items":[{"appid":7,"links":[{"link_type":1,"url":"https://www.youtube.com/c"},{"link_type":5,"url":"https://discord.gg/x"},
          {"url":"https://x.com/us"},{"url":"https://notx.com/a"},{"url":"javascript:alert(1)"},{"text":"no address"}]}]}}
        """))
        XCTAssertEqual(links.map(\.name), ["YouTube", "Discord", "X", "notx.com"])
        XCTAssertEqual(try CatalogAPI.readLinks(data(#"{"response":{}}"#)), [])
    }

    func testRequirementsWithoutAList() {
        XCTAssertEqual(Requirements.lines("<strong>Minimum:</strong><br><strong>Memory:</strong> 2 GB RAM<br />Any Mac"),
                       [.init(name: "Memory", value: "2 GB RAM"), .init(name: "", value: "Any Mac")])
        XCTAssertEqual(Requirements.lines(""), [])
    }

    func testStorePage() throws {
        let page = try StoreAPI.readPage(data("""
        {"7":{"success":true,"data":{"name":"N","short_description":"You &amp; <b>me</b> &quot;now&quot;","header_image":"https://x.y/h.jpg",
         "price_overview":{"currency":"UAH","initial":100,"final":100,"discount_percent":0},"platforms":{"windows":true,"mac":false,"linux":true},
         "controller_support":"full","dlc":[8,9],"demos":[{"appid":"77","description":""}],"categories":[{"id":2,"description":"Single-player"},{"id":1,"description":"Multi-player"},
           {"id":9,"description":"Co-op"},{"id":38,"description":"Online Co-op"},{"id":22,"description":"Steam Achievements"}],
         "supported_languages":"English<strong>*</strong>, Ukrainian, Spanish - Spain<br><strong>*</strong>languages with full audio support",
         "website":"https://www.seven.net","developers":["Us"],"publishers":["Them","Others"],
         "mac_requirements":{"minimum":"<ul><li><strong>OS:</strong> 10.15</li></ul>"},"linux_requirements":[],
         "pc_requirements":{"minimum":"<strong>Minimum:</strong><br><ul class='bb_ul'><li><strong>OS *:</strong> Windows&reg; 10<br></li><li>Needs a gamepad<br></li></ul>"},
         "genres":[{"id":"1","description":"Indie"}],"screenshots":[{"id":0,"path_thumbnail":"https://x.y/s.jpg","path_full":"https://x.y/full.jpg"}],
         "release_date":{"coming_soon":false,"date":"15 Sep, 2015"}}}}
        """), id: 7)
        XCTAssertEqual(page.about, "You & me \"now\"")
        XCTAssertEqual(page.genres, ["Indie"])
        XCTAssertEqual(page.developers + page.publishers, ["Us", "Them", "Others"])
        XCTAssertEqual(page.links.map(\.name), ["Website"])
        XCTAssertEqual(page.modes, ["Single-player", "Online Co-op"])
        XCTAssertEqual(page.controller, "Full support")
        XCTAssertEqual(page.languages, [.init(name: "English", voiced: true), .init(name: "Ukrainian", voiced: false), .init(name: "Spanish - Spain", voiced: false)])
        XCTAssertEqual(page.dlcIds, [8, 9])
        XCTAssertEqual(page.demo, 77)
        XCTAssertEqual(try JSONDecoder().decode(StorePage.self, from: JSONEncoder().encode(page)), page, "it is kept on disk")
        XCTAssertEqual(page.platforms.names, "Windows, Linux")
        XCTAssertEqual(page.requirements.systems.map(\.name), ["Windows"], "not for a system without the game, nor an empty one")
        XCTAssertEqual(page.requirements.systems.first?.minimum, [.init(name: "OS", value: "Windows® 10"), .init(name: "", value: "Needs a gamepad")])
        XCTAssertEqual(page.requirements.systems.first?.recommended, [])
        XCTAssertEqual(page.photos.map(\.full.absoluteString), ["https://x.y/full.jpg"])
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
        // the real folder is "Application Support", with a space
        let home = URL.temporaryDirectory.appending(path: "Application Support \(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: home) }
        let other = home.appending(path: "My disk")
        for folder in [home, other] {
            try FileManager.default.createDirectory(at: folder.appending(path: "steamapps"), withIntermediateDirectories: true)
        }
        let path = other.path(percentEncoded: false)
        try data("\"libraryfolders\" { \"0\" { \"path\" \"\(path)\" } }").write(to: home.appending(path: "steamapps/libraryfolders.vdf"))
        func manifest(_ id: Int, _ flags: Int, in folder: URL) throws {
            try data("\"AppState\" { \"appid\" \"\(id)\" \"StateFlags\" \"\(flags)\" }")
                .write(to: folder.appending(path: "steamapps/appmanifest_\(id).acf"))
        }
        try manifest(10, 4, in: home)
        try manifest(20, 6, in: other) // installed, an update waits
        try manifest(30, 1026, in: home) // still downloading
        XCTAssertEqual(SteamClient.installed(home: home), [10, 20])

        func game(_ id: Int, _ folder: String, _ apps: [String]) throws {
            try data("\"AppState\" { \"appid\" \"\(id)\" \"installdir\" \"\(folder)\" \"StateFlags\" \"4\" }")
                .write(to: other.appending(path: "steamapps/appmanifest_\(id).acf"))
            for app in apps {
                try FileManager.default.createDirectory(at: other.appending(path: "steamapps/common/\(folder)/\(app)/Contents"), withIntermediateDirectories: true)
            }
        }
        try game(40, "Observer", ["Observer.app"])
        try game(50, "Two", ["bin/Two Game.app", "Crash Reporter.app"])
        try game(60, "Many", ["One.app", "Other.app"])
        try game(70, "Files", ["data"])
        XCTAssertEqual(SteamClient.app(of: 40, home: home)?.lastPathComponent, "Observer.app")
        XCTAssertEqual(SteamClient.app(of: 50, home: home)?.lastPathComponent, "Two Game.app")
        XCTAssertNil(SteamClient.app(of: 60, home: home), "it is not clear which one is the game")
        XCTAssertNil(SteamClient.app(of: 70, home: home))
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
        XCTAssertEqual(Shortcut.of(Press(key: 19, command: true)), .discover)
        XCTAssertEqual(Shortcut.of(Press(key: 20, command: true)), .account)
        XCTAssertEqual(Shortcut.of(Press(key: 13)), .wish)
        XCTAssertEqual(Shortcut.of(Press(key: 11, command: true)), .sidebar)
        XCTAssertNil(Shortcut.of(Press(key: 13, command: true)), "⌘W closes the window")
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

    func testMovingThroughCards() {
        func next(_ index: Int, _ direction: Direction) -> Int? { CardGrid.next(from: index, count: 8, columns: 3, direction) }
        XCTAssertEqual(next(0, .right), 1)
        XCTAssertNil(next(0, .left))
        XCTAssertNil(next(1, .up))
        XCTAssertEqual(next(4, .up), 1)
        XCTAssertEqual(next(5, .down), 7, "the last row is shorter")
        XCTAssertNil(next(6, .down))
        XCTAssertNil(next(7, .right))
        XCTAssertEqual(CardGrid.columns(width: 1000, card: 168, gap: 18), 5)
        XCTAssertTrue(CardGrid.rows(count: 6, width: 600, step: 8) == (75, 1))
        XCTAssertTrue(CardGrid.rows(count: 76, width: 600, step: 8) == (75, 2))
        XCTAssertTrue(CardGrid.rows(count: 3, width: 0, step: 8) == (1, 3))
        XCTAssertEqual(CardGrid.columns(width: 100, card: 168, gap: 18), 1)
    }

    @MainActor
    func testAWalkWithTheKeyboard() async {
        let model = AppModel()
        model.startSample()
        model.columns = [.games: 4, .achievements: 2]
        XCTAssertEqual(model.game?.name, "Night Mail")
        XCTAssertTrue(model.handle(.right))
        XCTAssertEqual(model.game?.name, "Depth 400")
        XCTAssertTrue(model.handle(.down))
        XCTAssertEqual(model.game?.name, "Moth Season")
        XCTAssertTrue(model.handle(.open))
        XCTAssertEqual(model.screen, .game)
        for key in [Shortcut.up, .down] {
            XCTAssertTrue(model.handle(key))
            XCTAssertEqual(model.game?.name, "Moth Season", "up and down do not change the open game")
        }
        XCTAssertTrue(model.handle(.achievements))
        XCTAssertEqual(model.screen, .achievements)

        let first = model.achievement
        XCTAssertNotNil(first)
        XCTAssertTrue(model.handle(.open))
        XCTAssertTrue(model.closeUp)
        XCTAssertTrue(model.handle(.right))
        XCTAssertNotEqual(model.achievement, first)
        for screen in [Screen.achievements, .game, .library] {
            XCTAssertTrue(model.handle(.back))
            XCTAssertEqual(model.screen, screen)
        }
        XCTAssertFalse(model.closeUp)

        XCTAssertTrue(model.handle(.sidebar))
        XCTAssertFalse(model.sidebarShown)
        XCTAssertTrue(model.handle(.sidebar))
        XCTAssertTrue(model.sidebarShown)

        XCTAssertTrue(model.handle(.panel))
        model.query = "low"
        XCTAssertTrue(model.handle(.play))
        XCTAssertEqual(model.status, "Starting Low Moon")
    }

    @MainActor
    func testTheWishlistWithTheKeyboard() async {
        let model = AppModel()
        model.startSample()
        model.columns = [.games: 4, .wishes: 2]
        model.fold(.mac)
        XCTAssertFalse(model.handle(.wish), "W does nothing on an own game")
        XCTAssertTrue(model.handle(.down)) // eight games in two rows
        XCTAssertTrue(model.handle(.right))
        XCTAssertTrue(model.handle(.right))
        XCTAssertEqual(model.game?.name, "Spare Key")
        XCTAssertTrue(model.handle(.down))
        XCTAssertTrue(model.onWishes)
        XCTAssertEqual(model.hit?.name, "Moth and Lamp", "the closest one below")
        XCTAssertTrue(model.handle(.left))
        XCTAssertEqual(model.hit?.name, "Moon Post")
        XCTAssertTrue(model.handle(.up))
        XCTAssertFalse(model.onWishes)
        XCTAssertEqual(model.game?.name, "Slow Train North")
        XCTAssertTrue(model.handle(.down))
        XCTAssertTrue(model.handle(.wish))
        XCTAssertEqual(model.wishlist.map(\.name), ["Moth and Lamp"])
        XCTAssertEqual(model.hit?.name, "Moth and Lamp", "the next card is chosen")

        XCTAssertTrue(model.handle(.panel))
        model.query = "signal"
        XCTAssertEqual(model.rows.first?.note, "Store, 320 ₴")
        XCTAssertTrue(model.handle(.achievements)) // ⌥↩
        XCTAssertEqual(model.rows.first?.note, "Wishlist, 320 ₴")
        XCTAssertTrue(model.handle(.open))
        XCTAssertEqual(model.screen, .page)
        XCTAssertEqual(model.actionTitle, "Buy in Steam")
        XCTAssertTrue(model.handle(.wish))
        XCTAssertFalse(model.wishes(19))
        XCTAssertEqual(model.hit?.name, "Signal Keeper", "its page stays open")
        XCTAssertTrue(model.handle(.back))
        XCTAssertEqual(model.screen, .library)
        XCTAssertTrue(model.handle(.down))
        XCTAssertTrue(model.handle(.up))
    }

    @MainActor
    func testGroupsOfTheLibrary() async {
        let model = AppModel()
        model.startSample()
        model.columns = [.games: 8, .mac: 8, .wishes: 4]
        XCTAssertTrue(model.handle(.down))
        XCTAssertEqual(model.group, .mac)
        XCTAssertEqual(model.macGame?.name, "Paper Boats")
        XCTAssertFalse(model.handle(.achievements), "Steam knows nothing about it")
        XCTAssertTrue(model.handle(.play))
        XCTAssertEqual(model.status, "Starting Paper Boats")
        XCTAssertTrue(model.handle(.open))
        XCTAssertEqual(model.screen, .mac)
        XCTAssertTrue(model.handle(.back))
        XCTAssertTrue(model.handle(.down))
        XCTAssertTrue(model.onWishes)

        model.fold(.wishes)
        XCTAssertEqual(model.group, .games, "nothing stays chosen in a folded group")
        XCTAssertTrue(model.handle(.down))
        XCTAssertTrue(model.handle(.down))
        XCTAssertEqual(model.group, .mac)

        XCTAssertTrue(model.handle(.panel))
        model.query = "quiet"
        XCTAssertEqual(model.rows.first?.note, "On this Mac")
        XCTAssertTrue(model.handle(.open))
        XCTAssertEqual(model.macGame?.name, "Quiet Hills")
        if let game = model.macGame { model.remove(game) }
        XCTAssertEqual(model.macGames.map(\.name), ["Paper Boats"])
        XCTAssertEqual(model.screen, .library)
    }

    func testSimilarToSeveralComesFirst() {
        let a = Discover.Seed(id: 1, name: "A"), b = Discover.Seed(id: 2, name: "B")
        let found = Discover.rank([(a, [10, 11, 12, 99]), (b, [13, 12, 2])], without: [99, 1, 2])
        XCTAssertEqual(found.map(\.id), [12, 10, 13, 11], "12 is like both")
        XCTAssertEqual(Set(found[0].because), ["A", "B"])
        XCTAssertEqual(found[1].because, ["A"])
    }

    func testSeedsOfDiscover() {
        let wishes = (1...3).map { StoreHit(id: $0, name: "W\($0)", price: nil, image: nil, mac: true) }
        let games = [Game(id: 3, name: "W3", minutes: 900, lastPlayed: nil, icon: nil), Game(id: 8, name: "Little", minutes: 20, lastPlayed: nil, icon: nil),
                     Game(id: 9, name: "Much", minutes: 500, lastPlayed: nil, icon: nil)]
        XCTAssertEqual(Discover.seeds(wishlist: wishes, games: games).map(\.id), [1, 2, 3, 9])
        let many = (1...20).map { StoreHit(id: $0, name: "", price: nil, image: nil, mac: true) }
        XCTAssertEqual(Discover.seeds(wishlist: many, games: games).count, 12, "played games are not needed")
    }

    func testNumbersOnThePageOfSimilarGames() {
        let marked = #"<a href="https://store.steampowered.com/app/5/X"></a><div data-ds-appid="10"></div><div data-ds-appid="7"></div><div data-ds-appid="10"></div><div data-ds-appid="1,2"></div>"#
        XCTAssertEqual(Discover.ids(in: marked, without: 7), [10])
        XCTAssertEqual(Discover.ids(in: #"<a href="https://store.steampowered.com/app/5/X/?a=1">"#, without: 7), [5], "links when nothing is marked")
        XCTAssertEqual(Discover.ids(in: "Sorry", without: 7), [])
    }

    func testFreeGamesStayWithoutSteam() {
        XCTAssertEqual(AppModel.wished(steam: [1, 2], kept: [2, 570]), [1, 2, 570])
        XCTAssertEqual(AppModel.wished(steam: [], kept: [570]), [570])
    }

    func testSwipeLeadsBack() {
        func swipe(_ steps: [(CGFloat, CGFloat)], allowed: Bool = true) -> Int {
            var swipe = Swipe()
            var count = swipe.isBack(.began, right: 0, down: 0, allowed: allowed) ? 1 : 0
            for step in steps where swipe.isBack(.moved, right: step.0, down: step.1) { count += 1 }
            return count
        }
        XCTAssertEqual(swipe(Array(repeating: (20, 1), count: 30)), 1, "once for a touch")
        XCTAssertEqual(swipe(Array(repeating: (-20, 1), count: 30)), 0, "to the left")
        XCTAssertEqual(swipe(Array(repeating: (10, 20), count: 30)), 0, "scrolling down a little aslant")
        XCTAssertEqual(swipe(Array(repeating: (0, 20), count: 5) + Array(repeating: (40, 0), count: 20)), 0, "scrolled first")
        XCTAssertEqual(swipe([(30, 0), (20, 0)]), 0, "too short")
        XCTAssertEqual(swipe(Array(repeating: (20, 1), count: 30), allowed: false), 0)
    }

    func testEveryLookAtDiscoverBringsOtherGames() {
        var deck = Discover.Deck(pool: (1...50).map { Discover.Match(id: $0, because: []) })
        XCTAssertEqual(deck.deal(20, without: [1])?.map(\.id), Array(2...21))
        XCTAssertEqual(deck.deal(20, without: [1])?.map(\.id), Array(22...41))
        XCTAssertEqual(deck.deal(20, without: [1])?.map(\.id), Array(42...50))
        XCTAssertNil(deck.deal(20, without: []), "one is not worth a look")
        XCTAssertEqual(deck.deal(20, without: [], fewWillDo: true)?.map(\.id), [1])
        XCTAssertNil(deck.deal(20, without: [], fewWillDo: true))
        let many = (1...30).map { StoreHit(id: $0, name: "", price: nil, image: nil, mac: true) }
        XCTAssertEqual((0...3).map { Discover.seeds(wishlist: many, games: [], turn: $0).first?.id }, [1, 13, 25, 1])
    }

    @MainActor
    func testNewGamesInDiscover() async {
        let model = AppModel()
        model.startSample()
        model.onlyMac = false
        XCTAssertTrue(model.handle(.discover))
        XCTAssertTrue(model.handle(.refresh))
        XCTAssertEqual(model.hit?.name, "Night Freight")
    }

    @MainActor
    func testDiscoverWithTheKeyboard() async {
        let model = AppModel()
        model.startSample()
        model.onlyMac = false
        XCTAssertTrue(model.handle(.discover))
        XCTAssertEqual(model.hit?.name, "Signal Keeper")
        XCTAssertEqual(model.shownDiscoveries.first?.reason, "Like Moon Post, Moth and Lamp")
        XCTAssertTrue(model.handle(.right))
        XCTAssertEqual(model.hit?.name, "Night Freight")
        model.onlyMac = true
        XCTAssertEqual(model.hit?.name, "Signal Keeper", "what is hidden cannot stay chosen")
        model.onlyMac = false
        XCTAssertTrue(model.handle(.wish))
        XCTAssertTrue(model.wishes(19))
        XCTAssertTrue(model.handle(.open))
        XCTAssertEqual(model.backTitle, "Discover")
        XCTAssertTrue(model.handle(.right))
        XCTAssertEqual(model.hit?.name, "Night Freight")
        XCTAssertTrue(model.handle(.back))
        XCTAssertEqual(model.screen, .discover)
        XCTAssertEqual(model.hit?.name, "Night Freight")
    }

    @MainActor
    func testArrowsKeepToTheListAGameWasOpenedFrom() async {
        let model = AppModel()
        model.startSample()
        model.onlyMac = false
        XCTAssertTrue(model.handle(.discover)) // now the games of Discover are known too
        XCTAssertTrue(model.handle(.library))
        let wishes = model.wishlist.map(\.id), found = model.shownDiscoveries.map(\.id)
        func walk() -> [Int] {
            var ids = [model.hit!.id]
            for _ in 0..<6 {
                XCTAssertTrue(model.handle(.right))
                if ids.last != model.hit!.id { ids.append(model.hit!.id) }
            }
            return ids
        }
        model.open(hit: wishes[0])
        XCTAssertEqual(walk(), wishes, "only the wishlist")
        XCTAssertTrue(model.handle(.back))
        XCTAssertEqual(model.screen, .library)
        XCTAssertTrue(model.handle(.discover))
        model.open(discovered: found[0])
        XCTAssertEqual(walk(), found, "only Discover")

        model.open(hit: wishes[0])
        let similar = model.shownDiscoveries.map(\.hit)
        model.open(from: similar[0], among: similar)
        XCTAssertEqual(walk(), similar.map(\.id))
        XCTAssertTrue(model.handle(.back))
        XCTAssertEqual(walk(), wishes, "the way back leads to the old list")
    }

    @MainActor
    func testSimilarGamesOnThePageOfAGame() async {
        let model = AppModel()
        model.startSample()
        model.open(game: model.games[0].id)
        XCTAssertEqual(model.screen, .game)
        let own = model.game!
        await model.findSimilar(to: own.id)
        let first = model.similar[own.id]![0]
        model.open(from: first, among: [first])
        XCTAssertEqual(model.screen, .page)
        XCTAssertEqual(model.hit?.id, first.id)
        await model.findSimilar(to: first.id)
        XCTAssertFalse(model.similar[first.id]!.contains { $0.id == first.id })
        model.open(from: model.similar[first.id]![0], among: model.similar[first.id]!)
        XCTAssertEqual(model.backTitle, first.name)
        XCTAssertTrue(model.handle(.back))
        XCTAssertEqual(model.hit?.id, first.id)
        XCTAssertTrue(model.handle(.back))
        XCTAssertEqual(model.screen, .game)
        XCTAssertEqual(model.game?.id, own.id)
    }

    func testTheBarcodeFitsAndStaysTheSame() {
        let bars = Barcode.bars("76561190000000002", length: 190)
        XCTAssertEqual(bars, Barcode.bars("76561190000000002", length: 190))
        XCTAssertEqual(bars.first, Barcode.Bar(start: 0, thick: 2))
        XCTAssertTrue(bars.allSatisfy { $0.start + $0.thick <= 190 })
        XCTAssertGreaterThan(bars.last?.start ?? 0, 180, "it goes on to the end")
        XCTAssertEqual(Barcode.bars("", length: 190), [])
    }

    @MainActor
    func testThePageForChangingTheProfile() {
        XCTAssertEqual(ProfilePage.address(.avatar, of: "76561190000000002", remembered: false).absoluteString,
                       "https://steamcommunity.com/profiles/76561190000000002/edit/avatar")
        XCTAssertEqual(ProfilePage.address(.info, of: "1", remembered: true).absoluteString,
                       "https://login.steampowered.com/jwt/refresh?redir=https%3A%2F%2Fsteamcommunity%2Ecom%2Fprofiles%2F1%2Fedit%2Finfo")
    }

    func testTheKeyIsForItsOwnerOnly() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = KeyStore(folder: folder)
        XCTAssertNil(store.read())
        XCTAssertTrue(store.save("ABC"))
        XCTAssertTrue(store.save("DEF"), "a new key takes the place of the old one")
        XCTAssertEqual(store.read(), "DEF")
        let rights = try FileManager.default.attributesOfItem(atPath: store.file.path)[.posixPermissions] as? Int
        XCTAssertEqual(rights, 0o600)
    }

    func testEveryKeyHasItsCap() {
        XCTAssertEqual(KeyNames.split("⌘K"), ["⌘", "K"])
        XCTAssertEqual(KeyNames.split("⌥↩"), ["⌥", "↩"])
        XCTAssertEqual(KeyNames.split("Esc"), ["Esc"])
        XCTAssertEqual(KeyNames.split(""), [])
    }

    @MainActor
    func testKeysShowWhileCommandIsHeld() async throws {
        let hints = KeyHints(delay: .milliseconds(20))
        hints.command(held: true)
        hints.command(held: false)
        try await Task.sleep(for: .milliseconds(80))
        XCTAssertFalse(hints.shown, "a quick press shows nothing")
        hints.command(held: true)
        XCTAssertFalse(hints.shown)
        try await Task.sleep(for: .milliseconds(80))
        XCTAssertTrue(hints.shown)
        hints.command(held: false)
        XCTAssertFalse(hints.shown)
    }

    func testWhatTheAppStoreSays() throws {
        let page = try XCTUnwrap(AppStoreAPI.read(data("""
        {"resultCount":1,"results":[{"trackName":"Farm","description":"Grow","artistName":"Us","genres":["Games","Simulation"],"averageUserRating":4.77,
          "userRatingCount":785,"releaseDate":"2018-10-24T07:00:00Z","fileSizeBytes":"463694848","languageCodesISO2A":["EN","UK"],
          "ipadScreenshotUrls":[],"screenshotUrls":["https://x.mzstatic.com/a/b.png/392x696bb.jpg"],"trackViewUrl":"https://apps.apple.com/app/id1",
          "sellerUrl":"https://farm.example/"}]}
        """)))
        XCTAssertEqual(page.genres, ["Simulation"])
        XCTAssertEqual(page.languages, ["English", "Ukrainian"])
        XCTAssertEqual(Format.size(page.size), "463 MB")
        XCTAssertEqual(page.photos.first?.full.lastPathComponent, "2000x2000bb.jpg")
        XCTAssertEqual(page.released, Date(timeIntervalSince1970: 1_540_364_400))
        XCTAssertNil(try AppStoreAPI.read(data(#"{"resultCount":0,"results":[]}"#)))
    }

    func testGamesAmongTheApps() throws {
        let root = URL.temporaryDirectory.appending(path: "My Apps \(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        func app(_ path: String, _ info: [String: Any], file: String = "Contents/Info.plist") throws {
            let file = root.appending(path: path).appending(path: file)
            try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try PropertyListSerialization.data(fromPropertyList: info, format: .xml, options: 0).write(to: file)
        }
        try app("Chess.app", ["CFBundleName": "Chess", "CFBundleShortVersionString": "3.1", "LSApplicationCategoryType": "public.app-category.role-playing-games"])
        try app("Vendor/Inside.app", ["LSApplicationCategoryType": "public.app-category.games"])
        try app("Steam.app", ["CFBundleIdentifier": "com.valvesoftware.steam", "LSApplicationCategoryType": "public.app-category.games"])
        try app("Notes.app", ["CFBundleName": "Notes", "LSApplicationCategoryType": "public.app-category.productivity"])
        try app("Silent.app", ["CFBundleName": "Silent"])
        try app("Pad.app", ["itemName": "Pad Game", "genre": "Games", "genreId": 6014, "itemId": 77], file: "Wrapper/iTunesMetadata.plist")
        XCTAssertEqual(Set(MacGame.find(in: [root]).map(\.name)), ["Chess", "Inside", "Pad Game"])

        XCTAssertEqual(MacGame.find(in: [root]).first { $0.name == "Pad Game" }?.appStoreId, 77)
        let silent = root.appending(path: "Silent.app").path(percentEncoded: false), all = MacGame.find(in: [root], added: [silent])
        XCTAssertTrue(all.contains { $0.name == "Silent" }, "added by hand")
        let chess = try XCTUnwrap(all.first { $0.name == "Chess" })
        XCTAssertEqual([chess.kind, chess.version], ["Role-playing", "3.1"])
        XCTAssertFalse(MacGame.find(in: [root], hidden: [chess.path]).contains(chess))
    }

    @MainActor
    func testTheWayBackFromAnAddition() async throws {
        let model = AppModel()
        model.startSample()
        model.open(game: 9)
        let addition = try XCTUnwrap(model.pages[9]?.dlc.first)
        model.open(from: addition, among: [addition])
        XCTAssertEqual(model.screen, .page)
        XCTAssertEqual(model.hit, addition)
        XCTAssertEqual(model.backTitle, "Depth 400")
        XCTAssertTrue(model.handle(.back))
        XCTAssertEqual(model.screen, .game)
        XCTAssertEqual(model.gameId, 9)
        XCTAssertTrue(model.handle(.back))
        XCTAssertEqual(model.screen, .library)
    }

    // MARK: the wishlist

    func testWishlistAnswers() throws {
        XCTAssertEqual(try CatalogAPI.readWishlist(data(#"{"response":{"items":[{"appid":7,"priority":0,"date_added":1},{"appid":9}]}}"#)), [7, 9])
        XCTAssertEqual(try CatalogAPI.readWishlist(data(#"{"response":{}}"#)), [])
    }

    func testCatalogReadsNumbersAsTextToo() throws {
        let items = try CatalogAPI.readItems(data("""
        {"response":{"store_items":[
          {"appid":7,"success":1,"name":"Seven","platforms":{"windows":true,"mac":true},
           "assets":{"asset_url_format":"steam/apps/7/${FILENAME}?t=1","header":"h.jpg","library_capsule":"ab/c.jpg"},
           "best_purchase_option":{"final_price_in_cents":"3300","original_price_in_cents":16500,"discount_pct":80}},
          {"appid":8,"name":"Eight","is_free":true},{"appid":9,"success":15}]}}
        """), currency: "UAH")
        XCTAssertEqual(Format.price(items[7]?.hit.price), "33 ₴")
        XCTAssertEqual(Format.discount(items[7]?.hit.price), 80)
        XCTAssertEqual(items[7]?.cover?.absoluteString, "https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/7/ab/c.jpg?t=1")
        XCTAssertEqual(Format.price(items[8]?.hit.price), "Free")
        XCTAssertNil(items[9])
    }

    func testWhoIsSignedIn() {
        let body = Data(#"{"sub":"76561190000000002","exp":1800000000}"#.utf8).base64EncodedString().replacingOccurrences(of: "=", with: "")
        let cookie = SessionCookie("76561190000000002%7C%7Chead.\(body).sign")
        XCTAssertEqual(cookie?.account, "76561190000000002")
        XCTAssertEqual(cookie?.works(now: Date(timeIntervalSince1970: 1_799_990_000)), true)
        XCTAssertEqual(cookie?.works(now: Date(timeIntervalSince1970: 1_800_000_000)), false)
        XCTAssertNil(SessionCookie("deleted"))
        XCTAssertNil(SessionCookie("76561190000000002%7C%7Cnot-a-token"))
    }

    func testDiscountsComeFirst() {
        func wish(_ name: String, _ initial: Int, _ final: Int) -> StoreHit {
            StoreHit(id: final, name: name, price: Price(currency: "UAH", initial: initial, final: final), image: nil, mac: true)
        }
        let sorted = AppModel.sorted([wish("B", 100, 100), wish("A", 200, 200), wish("C", 100, 50), wish("D", 100, 20)])
        XCTAssertEqual(sorted.map(\.name), ["D", "C", "A", "B"])
    }

    // MARK: texts, search, dots

    func testFormat() {
        XCTAssertEqual(Format.price(12345, "UAH"), "123.45 ₴")
        XCTAssertEqual(Format.price(905, "USD"), "$9.05")
        XCTAssertEqual(Format.price(129_900, "USD"), "$1,299")
        XCTAssertEqual(Format.price(129_900, "UAH"), "1\u{A0}299 ₴")
        XCTAssertEqual(Format.price(45_000_000, "VND"), "450\u{A0}000 ₫")
        XCTAssertEqual(Set(StoreRegion.all.map(\.currency)).count, 37)
        XCTAssertEqual(Set(StoreRegion.all.map(\.id)).count, StoreRegion.all.count)
        XCTAssertEqual(StoreRegion.currency(of: "UA"), "UAH")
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

    func testScenesMove() {
        for scene in DotScene.allCases {
            let first = scene.frame(at: 1)
            XCTAssertEqual(first.values.count, DotScene.cols * DotScene.rows)
            XCTAssertEqual(first, scene.frame(at: 1), "a frame depends only on the time")
            XCTAssertNotEqual(first, scene.frame(at: 1.5))
            XCTAssertNotEqual(first, scene.frame(at: 5000), "nothing breaks after an hour")
        }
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
