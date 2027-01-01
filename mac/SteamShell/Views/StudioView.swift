import SwiftUI

/// A developer or a publisher: a few words, links and the games.
struct StudioView: View {
    let model: AppModel

    var body: some View {
        if let key = model.studioKey {
            let studio = model.studios[key]
            ScrollViewReader { scroll in
                ScrollView {
                    VStack(alignment: .leading, spacing: Look.gap) {
                        BackButton(title: model.backTitle) { model.leavePage() }
                        header(key, studio)
                        if let studio {
                            games(studio)
                        } else if let problem = model.studioProblem {
                            Text(problem).foregroundStyle(.secondary).card()
                        } else {
                            ScenePlayer(scene: .beam).frame(maxWidth: Look.main).frame(height: 200)
                        }
                    }
                    .page()
                }
                .onChange(of: model.hitId) { _, id in if let id { scroll.scrollTo(id) } }
            }
            .navigationTitle(key.name)
        }
    }

    private func header(_ key: Studio.Key, _ studio: Studio?) -> some View {
        HStack(alignment: .top, spacing: 24) {
            if let picture = studio?.picture {
                AsyncImage(url: picture) { $0.resizable().aspectRatio(contentMode: .fit) } placeholder: { Look.card }
                    .frame(width: 104, height: 104)
                    .clipShape(.rect(cornerRadius: Look.small))
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    let kind = studio?.kind ?? key.kind
                    Text(kind == .developer ? "Developer" : kind == .publisher ? "Publisher" : "You follow").foregroundStyle(.secondary)
                    Text(key.name).font(.pageTitle).lineLimit(2).minimumScaleFactor(0.7)
                }
                if let about = studio?.about, !about.isEmpty {
                    Text(about).font(.reading).lineSpacing(3).lineLimit(4).textSelection(.enabled).frame(maxWidth: Look.main, alignment: .leading)
                }
                ScrollView(.horizontal) {
                    HStack(spacing: 8) {
                        ForEach(studio?.links ?? [], id: \.self) { LinkButton(title: $0.name, url: $0.url) }
                        if let page = (studio?.kind ?? key.kind).page(key.name) { LinkButton(title: "Steam", url: page) }
                    }
                }
                .scrollIndicators(.never)
            }
        }
    }

    @ViewBuilder private func games(_ studio: Studio) -> some View {
        if studio.games.isEmpty {
            Text("No games of this studio were found in the store of your region.").foregroundStyle(.secondary).card()
        } else {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Text("Games").font(.groupTitle)
                    let loading = model.studioLoading == model.studioKey
                    Text(loading ? "\(studio.games.count) of \(studio.total)" : "\(studio.games.count)").foregroundStyle(.secondary).monospacedDigit()
                    if loading { DotSpinner() }
                }
                Cards(model: model, group: .studio, card: 200, gap: 14) {
                    ForEach(studio.games) { hit in
                        Card(title: hit.name, urls: model.headers(of: hit), seed: hit.id, shape: 460.0 / 215, chosen: hit.id == model.hitId) {
                            model.open(from: hit, among: studio.games)
                        } note: {
                            HStack(spacing: 6) {
                                if model.owns(hit.id) { Text("In library") }
                                Spacer(minLength: 4)
                                StoreNote(model: model, hit: hit, atEnd: true).fixedSize()
                            }
                        }
                    }
                }
                .padding(.horizontal, -Look.ring)
            }
            .padding(.top, 20)
        }
    }
}
