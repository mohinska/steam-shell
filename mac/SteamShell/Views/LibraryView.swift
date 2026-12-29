import SwiftUI

struct LibraryView: View {
    let model: AppModel

    var body: some View {
        if let game = model.game {
            ScrollView {
                VStack(alignment: .leading, spacing: Look.gap) {
                    DotPicture(image: model.art).frame(height: 264)
                    HStack(spacing: 24) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(game.name).font(.system(size: 32, weight: .bold)).lineLimit(2).minimumScaleFactor(0.7)
                            Text(Format.played(game.lastPlayed)).foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 0)
                        DotNumber(text: Format.hours(game.minutes), label: "Time played")
                        MainButton(title: model.actionTitle, keys: "⌘↩") { model.mainAction() }
                    }
                    .padding(.horizontal, 4)
                    achievements
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 24)
            }
            .navigationTitle("Library")
        } else {
            ContentUnavailableView(model.busy ? "Loading your library" : "No games yet", systemImage: "square.grid.3x3",
                                   description: Text(model.busy ? "This takes a moment the first time." : "Press ⌘R to sync with Steam."))
        }
    }

    @ViewBuilder private var achievements: some View {
        if let set = model.set, set.total > 0 {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    Text("Achievements").font(.system(size: 16, weight: .bold))
                    Text("\(set.doneCount) of \(set.total)").foregroundStyle(.secondary)
                    Spacer()
                    SmallButton(title: "See all", keys: "A") { model.go(.achievements) }
                }
                AchievementStrip(set: set).frame(height: 56)
                VStack(spacing: 0) {
                    ForEach(next(set)) { item in
                        Divider()
                        HStack(spacing: 14) {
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
                }
            }
            .card()
        } else {
            Text(model.set == nil ? "Achievements are loading, or Steam does not share them." : "This game has no achievements.")
                .foregroundStyle(.secondary)
                .card()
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
    private enum Filter: String, CaseIterable { case all = "All", unlocked = "Unlocked", left = "Left" }
    let model: AppModel
    @State private var filter = Filter.all

    var body: some View {
        if let game = model.game, let set = model.set, set.total > 0 {
            ScrollView {
                VStack(alignment: .leading, spacing: Look.gap) {
                    HStack(spacing: 32) {
                        DotNumber(text: "\(set.doneCount)/\(set.total)", dot: 10, label: "Unlocked")
                        VStack(alignment: .leading, spacing: 12) {
                            Text(game.name).font(.system(size: 24, weight: .bold)).lineLimit(1)
                            AchievementStrip(set: set).frame(height: 50)
                        }
                    }
                    .card(padding: 24)

                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 6) {
                            ForEach(Filter.allCases, id: \.self) { item in
                                SmallButton(title: item.rawValue, on: filter == item) { filter = item }
                            }
                            Spacer()
                            Text("Share of players who have it").font(.system(size: 13)).foregroundStyle(.secondary)
                        }
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 380), spacing: 28)], spacing: 4) {
                            ForEach(shown(set)) { item in row(item) }
                        }
                    }
                    .card(padding: 16)
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 24)
            }
            .navigationTitle("Achievements")
        } else {
            ContentUnavailableView("No achievements to show", systemImage: "rosette",
                                   description: Text("The game has none, or Steam does not share them. Esc goes back."))
        }
    }

    private func shown(_ set: AchievementSet) -> [Achievement] {
        switch filter {
        case .all: set.ordered
        case .unlocked: set.ordered.filter(\.done)
        case .left: set.left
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
        .frame(height: 64)
    }
}
