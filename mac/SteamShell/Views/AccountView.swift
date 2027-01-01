import SwiftUI

/// The ticket of the player, and the settings below it.
struct AccountView: View {
    @Bindable var model: AppModel

    var body: some View {
        ScrollView {
            VStack(spacing: 30) {
                TicketView(model: model)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 380), spacing: Look.gap, alignment: .top)], spacing: 24) {
                    group("This Mac") {
                        line("Theme") { ThemeSwitch(chosen: $model.theme, width: Look.wide) }
                        line("Hide Steam when a game starts") { toggle("Hide Steam when a game starts", $model.quietSteam) }
                        line("Start games without Steam") {
                            toggle("Start games without Steam", $model.directPlay)
                                .help("Faster. Without a running Steam hours, achievements and cloud saves do not count.")
                        }
                        line("Open at login") { toggle("Open at login", $model.atLogin) }
                        line("Global shortcut", last: true) {
                            ChoiceButton(title: "Global shortcut", options: HotKey.Choice.allCases.map { ($0, $0.rawValue) }, chosen: $model.hotKey, width: Look.wide)
                        }
                    }
                    group("Steam") {
                        line("Store region") {
                            ChoiceButton(title: "Store region", options: StoreRegion.all.map { ($0.id, $0.label) }, chosen: $model.region, width: Look.wide)
                        }
                        if !model.sample {
                            line("Sign-in for the wishlist") {
                                SmallButton(title: model.signedIn ? "Sign out" : "Sign in", width: Look.wide) { model.signedIn ? model.signOut() : model.signIn() }
                            }
                        }
                        line("Web API key") {
                            SmallButton(title: model.sample ? "Connect" : "Replace", width: Look.wide) { model.changeKey() }
                        }
                        line("Password and Steam Guard", last: true) {
                            SmallButton(title: "Open Steam", width: Look.wide) { model.openSteamAccount() }
                        }
                    }
                }
                VStack(spacing: 10) {
                    if !model.sample { SmallButton(title: "Check for updates") { Updates.shared.checkNow() } }
                    Text(Updates.shared.note.isEmpty ? Self.version : Self.version + ". " + Updates.shared.note)
                        .font(.small)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
            }
            .frame(maxWidth: 1000)
            .padding(.top, Look.gap)
            .page()
            .frame(maxWidth: .infinity)
        }
        .navigationTitle("Account")
    }

    private static let version: String = {
        let info = Bundle.main.infoDictionary ?? [:]
        return "Steam Shell \(info["CFBundleShortVersionString"] as? String ?? ""), build \(info["CFBundleVersion"] as? String ?? "")"
    }()

    private func group(_ title: String, @ViewBuilder lines: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.groupTitle)
            VStack(spacing: 0) { lines() }.card(padding: 0)
        }
    }

    private func toggle(_ title: String, _ on: Binding<Bool>) -> some View {
        Toggle(title, isOn: on).toggleStyle(.switch).controlSize(.small).labelsHidden()
    }

    private func line(_ title: String, last: Bool = false, @ViewBuilder control: () -> some View) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 20) {
                Text(title).font(.system(size: 14, weight: .medium)).lineLimit(1)
                Spacer(minLength: 8)
                control()
            }
            .frame(height: 48)
            if !last { Divider() }
        }
        .padding(.horizontal, 18)
    }
}

/// The first start: the key and the account.
struct ConnectView: View {
    let model: AppModel
    @State private var key = ""
    @State private var account = ""
    @State private var found: SteamClient.Account?

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            ScenePlayer(scene: model.busy ? .run : .dive).frame(height: 144)
            Text("Connect your library").font(.heading)
            Text("Steam gives your games and achievements to apps that have your own free key. It stays on this Mac and goes only to Steam.")
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Web API key").fontWeight(.semibold)
                    Spacer()
                    LinkButton(title: "Get a key", url: URL(string: "https://steamcommunity.com/dev/apikey")!)
                }
                SecureField("32 characters", text: $key)
            }
            VStack(alignment: .leading, spacing: 6) {
                Text("Steam account").fontWeight(.semibold)
                TextField("Link to your profile", text: $account)
                if let found, account == found.id {
                    Text("Found on this Mac: \(found.name)").font(.small).foregroundStyle(.secondary)
                }
            }
            if let problem = model.problem { Text(problem).foregroundStyle(Look.last) }
            HStack(spacing: 12) {
                MainButton(title: model.busy ? "Connecting" : "Connect", keys: "↩", action: connect).disabled(model.busy)
                if model.connected || model.sample {
                    SmallButton(title: "Cancel", keys: "Esc") { model.cancelConnecting() }
                } else {
                    SmallButton(title: "Look around with sample games") { model.startSample() }
                }
            }
        }
        .textFieldStyle(.roundedBorder)
        .controlSize(.large)
        .onSubmit(connect)
        .frame(width: 460)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onAppear {
            found = SteamClient.account()
            if account.isEmpty { account = found?.id ?? "" }
        }
    }

    private func connect() {
        guard !model.busy else { return }
        Task { if await model.connect(key: key, account: account) { key = "" } }
    }
}
