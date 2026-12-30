import SwiftUI

/// A developer or a publisher: a few words, links and the games.
struct StudioView: View {
    let model: AppModel

    var body: some View {
        if let key = model.studioKey {
            let studio = model.studios[key]
            ScrollViewReader { scroll in
                ScrollView {
                    VStack(alignment: .leading, spacing: 22) {
                        BackButton(title: model.backTitle) { model.leavePage() }
                        header(key, studio)
                        if let studio {
                            games(studio)
                        } else if let problem = model.studioProblem {
                            Text(problem).foregroundStyle(.secondary).card()
                        } else {
                            ScenePlayer(scene: .beam).frame(maxWidth: 640).frame(height: 200)
                        }
                    }
                    .padding(.horizontal, 24)
                    .padding(.bottom, 24)
                }
                .onChange(of: model.hitId) { _, id in if let id { scroll.scrollTo(id) } }
            }
            .navigationTitle(key.name)
        }
    }

    private func header(_ key: Studio.Key, _ studio: Studio?) -> some View {
        HStack(alignment: .top, spacing: 22) {
            if let picture = studio?.picture {
                AsyncImage(url: picture) { $0.resizable().aspectRatio(contentMode: .fit) } placeholder: { Look.card }
                    .frame(width: 104, height: 104)
                    .clipShape(.rect(cornerRadius: 6))
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    let kind = studio?.kind ?? key.kind
                    Text(kind == .developer ? "Developer" : kind == .publisher ? "Publisher" : "You follow").foregroundStyle(.secondary)
                    Text(key.name).font(.system(size: 32, weight: .bold)).lineLimit(2).minimumScaleFactor(0.7)
                }
                if let about = studio?.about, !about.isEmpty {
                    Text(about).font(.system(size: 14)).lineSpacing(3).lineLimit(4).textSelection(.enabled).frame(maxWidth: 680, alignment: .leading)
                }
                ScrollView(.horizontal) {
                    HStack(spacing: 8) {
                        ForEach(studio?.links ?? [], id: \.self) { link($0.name, $0.url) }
                        if let page = (studio?.kind ?? key.kind).page(key.name) { link("Steam", page) }
                    }
                }
                .scrollIndicators(.never)
            }
        }
        .padding(.horizontal, 4)
    }

    private func link(_ name: String, _ url: URL) -> some View {
        Link(destination: url) {
            HStack(spacing: 6) {
                Text(name)
                Image(systemName: "arrow.up.right").font(.system(size: 10, weight: .semibold)).foregroundStyle(.secondary)
            }
            .font(.system(size: 13, weight: .semibold))
            .padding(.horizontal, 12)
            .frame(height: 30)
            .background(.quaternary, in: .rect(cornerRadius: Look.small))
        }
        .foregroundStyle(.primary)
        .help(url.host() ?? "")
    }

    @ViewBuilder private func games(_ studio: Studio) -> some View {
        if studio.games.isEmpty {
            Text("No games of this studio were found in the store of your region.").foregroundStyle(.secondary).card()
        } else {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    Text("Games").font(.system(size: 18, weight: .bold))
                    let loading = model.studioLoading == model.studioKey
                    Text(loading ? "\(studio.games.count) of \(studio.total)" : "\(studio.games.count)").foregroundStyle(.secondary).monospacedDigit()
                    if loading { DotSpinner() }
                }
                .padding(.horizontal, 6)
                Cards(model: model, group: .studio, card: 200, gap: 14) {
                    ForEach(studio.games) { hit in
                        Card(title: hit.name, urls: model.headers(of: hit), seed: hit.id, shape: 460.0 / 215, chosen: hit.id == model.hitId) {
                            model.open(from: hit)
                        } note: {
                            HStack(spacing: 6) {
                                if model.owns(hit.id) { Text("In library") }
                                Spacer(minLength: 4)
                                StoreNote(model: model, hit: hit, atEnd: true).fixedSize()
                            }
                        }
                    }
                }
            }
        }
    }
}
