import SwiftUI

/// The games as cards, last played first, and the wishlist below.
struct LibraryView: View {
    let model: AppModel

    var body: some View {
        if model.games.isEmpty, model.macGames.isEmpty {
            if model.busy {
                VStack(spacing: 16) {
                    ScenePlayer(scene: .run).frame(width: 520, height: 163)
                    Text("Loading your library").font(.system(size: 20, weight: .bold))
                    Text("This takes a moment the first time.").foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ContentUnavailableView("No games yet", systemImage: "square.grid.3x3", description: Text("Press ⌘R to sync with Steam."))
            }
        } else {
            ScrollViewReader { scroll in
                ScrollView {
                    // a title stands close to its own cards and well away from those above it
                    VStack(alignment: .leading, spacing: 8) {
                    title("Games", model.games.count, .games)
                    if !model.folded.contains(.games) { Cards(model: model, group: .games, card: 132, gap: 14) {
                        ForEach(model.games) { game in
                            Card(title: game.name, urls: covers(game), seed: game.id, shape: 2.0 / 3, chosen: model.group == .games && game.id == model.gameId) {
                                model.open(game: game.id)
                            } note: {
                                HStack(spacing: 6) {
                                    Text(game.minutes > 0 ? "\(Format.hours(game.minutes)) h" : "Not played yet")
                                    Spacer(minLength: 0)
                                    if let set = model.achievements[game.id], set.total > 0 { Text("\(set.doneCount)/\(set.total)") }
                                    if !model.installed.contains(game.id) {
                                        Image(systemName: "arrow.down.circle").accessibilityLabel("Not installed")
                                    }
                                }
                                .monospacedDigit()
                            }
                        }
                    }
                    }
                    title("On this Mac", model.macGames.count, .mac).padding(.top, 20)
                    if !model.folded.contains(.mac) { macGames }
                    title("Wishlist", model.wishlist.count, .wishes).padding(.top, 20)
                    if !model.folded.contains(.wishes) { if model.wishlist.isEmpty { empty } else { wishes } }
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 24)
                    .springy(model.wishlist)
                    .springy(model.macGames)
                    .springy(model.folded)
                }
                .onChange(of: model.gameId) { _, id in if let id { scroll.scrollTo(id) } }
                .onChange(of: model.hitId) { _, id in if let id { scroll.scrollTo(id) } }
                .onChange(of: model.macId) { _, id in if let id { scroll.scrollTo(id) } }
            }
            .navigationTitle("Library")
        }
    }

    /// The name of a group; a click folds it.
    private func title(_ text: String, _ count: Int, _ group: CardGroup) -> some View {
        let folded = model.folded.contains(group)
        return HStack(spacing: 8) {
            Button { model.fold(group) } label: {
                HStack(spacing: 8) {
                    Image(systemName: "chevron.down").font(.system(size: 12, weight: .bold)).foregroundStyle(.secondary)
                        .rotationEffect(.degrees(folded ? -90 : 0))
                    Text(text).font(.system(size: 18, weight: .bold))
                    Text("\(count)").foregroundStyle(.secondary).monospacedDigit()
                }
                .frame(height: 30)
            }
            .buttonStyle(PressStyle())
            .accessibilityLabel("\(text), \(count), \(folded ? "folded" : "open")")
            Spacer()
            if group == .mac, !model.sample { SmallButton(title: "Add", icon: "plus") { model.addMacGames() } }
        }
        .padding(.horizontal, 6)
    }

    @ViewBuilder private var macGames: some View {
        if model.macGames.isEmpty {
            Text("No games found among your apps. Some do not say that they are games: add them by hand.").foregroundStyle(.secondary).card()
        } else {
            Cards(model: model, group: .mac, card: 104, gap: 14) {
                ForEach(model.macGames) { game in
                    MacCard(game: game, chosen: model.group == .mac && game.id == model.macId) { model.open(mac: game.id) }
                }
            }
        }
    }

    private var wishes: some View {
        Cards(model: model, group: .wishes, card: 184, gap: 14) {
            ForEach(model.wishlist) { hit in
                Card(title: hit.name, urls: pictures(hit), seed: hit.id, shape: 460.0 / 215, chosen: model.onWishes && hit.id == model.hitId) {
                    model.open(hit: hit.id)
                } note: {
                    HStack(spacing: 6) {
                        Text(Format.price(hit.price))
                        if Format.discount(hit.price) > 0 { Text("−\(Format.discount(hit.price))%").fontWeight(.semibold).foregroundStyle(.primary) }
                        Spacer(minLength: 0)
                    }
                    .monospacedDigit()
                }
            }
        }
    }

    private func pictures(_ hit: StoreHit) -> [URL] {
        let header = URL(string: "https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/\(hit.id)/header.jpg")
        return model.sample ? [] : [header, hit.image].compactMap { $0 }
    }

    private var empty: some View {
        HStack(spacing: 16) {
            ScenePlayer(scene: .moth).frame(width: 256, height: 80)
            Text(model.signedIn || model.sample ? "Nothing here yet. Find a game with ⌘K and press W on its page."
                : "Nothing to show. If your wishlist is private, sign in to Steam to see it here.")
                .foregroundStyle(.secondary)
            Spacer(minLength: 0)
            if !model.signedIn, !model.sample { SmallButton(title: "Sign in") { model.signIn() } }
        }
        .card()
    }

    private func covers(_ game: Game) -> [URL] {
        let base = "https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/\(game.id)/"
        return model.sample ? [] : [model.covers[game.id], URL(string: base + "library_600x900.jpg"), URL(string: base + "header.jpg")].compactMap { $0 }
    }
}

/// One game: its picture, hours and achievements.
struct GameView: View {
    let model: AppModel

    var body: some View {
        if let game = model.game {
            ScrollView {
                VStack(alignment: .leading, spacing: Look.gap) {
                    BackButton(title: "Library") { model.go(.library) }
                    HeroPicture(model: model, id: game.id)
                    HStack(spacing: 24) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(game.name).font(.system(size: 32, weight: .bold)).lineLimit(2).minimumScaleFactor(0.7)
                            HStack(spacing: 12) {
                                RatingNote(summary: model.reviews[game.id]?.summary)
                                Text(Format.played(game.lastPlayed)).foregroundStyle(.secondary)
                            }
                        }
                        Spacer(minLength: 0)
                        if let platforms = model.pages[game.id]?.platforms { SystemIcons(platforms: platforms) }
                        DotNumber(text: Format.hours(game.minutes), label: "Time played")
                        MainButton(title: model.actionTitle, keys: "⌘↩", used: model.used) { model.mainAction() }
                    }
                    .padding(.horizontal, 4)
                    HStack(alignment: .top, spacing: Look.gap) {
                        // two columns of their own, so that a short card on the left leaves no hole beside a long one
                        VStack(spacing: Look.gap) {
                            achievements
                            if let page = model.pages[game.id], !page.dlc.isEmpty { DLCCard(model: model, page: page).id(game.id) }
                            if let needs = model.pages[game.id]?.requirements, !needs.systems.isEmpty {
                                RequirementsCard(requirements: needs).id(game.id)
                            }
                            ReviewsCard(model: model, gameId: game.id).id(game.id)
                        }
                        .frame(maxWidth: 640)
                        if let page = model.pages[game.id] { DetailsCard(model: model, page: page, gameId: game.id).id(game.id).frame(width: 250) }
                    }
                    SimilarCard(model: model, gameId: game.id).id(game.id).frame(maxWidth: 640 + Look.gap + 250)
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 24)
            }
            .navigationTitle(game.name)
        }
    }

    @ViewBuilder private var achievements: some View {
        if let set = model.set, set.total > 0 {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    Text("Achievements").font(.system(size: 16, weight: .bold))
                    Text("\(set.doneCount) of \(set.total)").foregroundStyle(.secondary)
                    Spacer()
                    SmallButton(title: "See all", keys: "A") { model.openAchievements() }
                }
                AchievementStrip(set: set)
                VStack(spacing: 0) {
                    ForEach(next(set)) { item in
                        Divider()
                        Button { model.open(achievement: item.id) } label: { HStack(spacing: 14) {
                            AchievementIcon(item: item, side: 32)
                            Text(item.name).fontWeight(.semibold)
                            Text(item.detail).foregroundStyle(.secondary)
                            Spacer(minLength: 8)
                            Text(item.done ? "Latest unlocked" : item.share.map { "\(Format.share($0)) have it" } ?? "")
                                .font(.system(size: 13))
                                .foregroundStyle(item.done ? AnyShapeStyle(Look.last) : AnyShapeStyle(.secondary))
                        }
                        .lineLimit(1)
                        .frame(height: 50)
                        }
                        .buttonStyle(PressStyle())
                    }
                }
            }
            .card()
        } else {
            if model.set == nil, model.achievementsHidden {
                HStack(spacing: 16) {
                    Text("Steam keeps your achievements private. Set Game details to Public, then press ⌘R.").foregroundStyle(.secondary)
                    Spacer(minLength: 0)
                    Link("Privacy settings", destination: URL(string: "https://steamcommunity.com/my/edit/settings")!)
                }
                .card()
            } else if model.set == nil, let id = model.gameId, model.unanswered.contains(id) {
                Text("The achievements did not load. Press ⌘R to try again.").foregroundStyle(.secondary).card()
            } else if model.set == nil {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Achievements").font(.system(size: 16, weight: .bold))
                    StripLoader()
                }
                .card()
            } else {
                Text("This game has no achievements.").foregroundStyle(.secondary).card()
            }
        }
    }

    /// the last one unlocked, then those that most players have
    private func next(_ set: AchievementSet) -> [Achievement] {
        Array(((set.latest.map { [$0] } ?? []) + set.left).prefix(4))
    }
}

struct AchievementIcon: View {
    let item: Achievement
    let side: CGFloat

    var body: some View {
        Thumb(url: item.done ? item.icon : item.iconLocked ?? item.icon, seed: item.id.utf8.reduce(0) { $0 + Int($1) }, side: side, round: true)
            .opacity(item.done ? 1 : 0.55)
    }
}

struct AchievementsView: View {
    let model: AppModel

    var body: some View {
        if let game = model.game, let set = model.set, set.total > 0 {
            ScrollViewReader { scroll in ScrollView {
                VStack(alignment: .leading, spacing: Look.gap) {
                    BackButton(title: game.name) { model.go(.game) }
                    HStack(spacing: 32) {
                        DotNumber(text: "\(set.doneCount)/\(set.total)", dot: 10, label: "Unlocked")
                        VStack(alignment: .leading, spacing: 12) {
                            Text(game.name).font(.system(size: 24, weight: .bold)).lineLimit(1)
                            AchievementStrip(set: set)
                        }
                    }
                    .card(padding: 24)

                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 6) {
                            ForEach(AchievementFilter.allCases, id: \.self) { item in
                                SmallButton(title: item.rawValue, on: model.filter == item) { model.filter = item }
                            }
                            Spacer()
                            Text("Share of players who have it").font(.system(size: 13)).foregroundStyle(.secondary)
                        }
                        Cards(model: model, group: .achievements, card: 360, gap: 8) {
                            ForEach(model.shownAchievements) { item in
                                Button { model.open(achievement: item.id) } label: { row(item) }.buttonStyle(PressStyle())
                            }
                        }
                    }
                    .card(padding: 16)
                    .springy(model.filter)
                    .springy(model.achievementId)
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 24)
            }
            .onChange(of: model.achievementId) { _, id in if let id { scroll.scrollTo(id) } } }
            .navigationTitle("Achievements")
        } else {
            ContentUnavailableView("No achievements to show", systemImage: "rosette",
                                   description: Text("The game has none, or Steam does not share them. Esc goes back."))
        }
    }

    private func row(_ item: Achievement) -> some View {
        HStack(spacing: 14) {
            AchievementIcon(item: item, side: 44)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.name).font(.system(size: 15, weight: .semibold)).lineLimit(1)
                Text(item.detail.isEmpty ? "Hidden until unlocked" : item.detail).font(.system(size: 13)).foregroundStyle(.secondary).lineLimit(2)
            }
            Spacer(minLength: 8)
            VStack(alignment: .trailing, spacing: 2) {
                Text(Format.share(item.share)).fontWeight(.semibold).monospacedDigit()
                Text(item.done ? item.unlocked.map(Format.day) ?? "Unlocked" : "Locked").font(.system(size: 12)).foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 10)
        .frame(height: 64)
        .background(item.id == model.achievementId ? AnyShapeStyle(.quaternary) : AnyShapeStyle(.clear), in: .rect(cornerRadius: 10))
    }
}

/// One achievement up close: everything Steam knows about it.
struct CloseUpView: View {
    let model: AppModel
    let item: Achievement

    var body: some View {
        ZStack {
            Color.black.opacity(0.35).ignoresSafeArea().onTapGesture { model.closeAchievement() }.accessibilityHidden(true)
            VStack(spacing: 18) {
                Thumb(url: item.done ? item.icon : item.iconLocked ?? item.icon, seed: item.id.utf8.reduce(0) { $0 + Int($1) }, side: 128)
                VStack(spacing: 6) {
                    Text(item.name).font(.system(size: 24, weight: .bold)).multilineTextAlignment(.center)
                    Text(item.detail.isEmpty ? "A hidden achievement. Steam does not say how to get it." : item.detail)
                        .font(.system(size: 15))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .textSelection(.enabled)
                }
                Text(item.done ? item.unlocked.map { "Unlocked \(Format.moment($0))" } ?? "Unlocked" : "Not unlocked yet")
                    .fontWeight(.semibold)
                    .foregroundStyle(item.done ? AnyShapeStyle(.primary) : AnyShapeStyle(.secondary))
                if let share = item.share { rarity(share) }
                HStack(spacing: 8) {
                    SmallButton(title: "Previous", keys: "←") { model.move(.left) }
                    SmallButton(title: "Next", keys: "→") { model.move(.right) }
                    Spacer()
                    if !model.sample { SmallButton(title: "Open in Steam") { model.openAchievementsInSteam() } }
                    SmallButton(title: "Close", keys: "Esc") { model.closeAchievement() }
                }
            }
            .padding(28)
            .frame(width: 500)
            .background(.regularMaterial, in: .rect(cornerRadius: 16))
            .overlay { RoundedRectangle(cornerRadius: 16).strokeBorder(.separator) }
            .shadow(color: .black.opacity(0.3), radius: 30, y: 16)
        }
        .accessibilityAddTraits(.isModal)
    }

    /// twenty dots, as many filled as twentieths of the players have it
    private func rarity(_ share: Double) -> some View {
        VStack(spacing: 8) {
            HStack(spacing: 5) {
                ForEach(0..<20, id: \.self) { index in
                    Rectangle().fill(.primary.opacity(Double(index) < max(share / 5, 1) ? 0.9 : 0.15)).frame(width: 12, height: 12)
                }
            }
            .accessibilityHidden(true)
            Text("\(Format.share(share)) of players have it").font(.system(size: 13)).foregroundStyle(.secondary)
        }
    }
}
