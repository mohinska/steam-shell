import SwiftUI

struct AccountView: View {
    @Bindable var model: AppModel
    private static let regions = [("UA", "Ukraine, ₴"), ("PL", "Poland, zł"), ("DE", "Germany, €"), ("GB", "United Kingdom, £"), ("US", "United States, $")]

    var body: some View {
        ScrollView {
            HStack(alignment: .top, spacing: Look.gap) {
                VStack(alignment: .leading, spacing: 18) {
                    Thumb(url: model.profile?.avatar, seed: 6, side: 88)
                    Text(model.profile?.name ?? "Your account").font(.system(size: 26, weight: .bold)).lineLimit(2)
                    number(model.games.count, "games in library").padding(.top, 60)
                    number(model.unlockedInAll, "achievements unlocked")
                }
                .card(padding: 24)
                .frame(width: 280)

                VStack(spacing: 0) {
                    line("Appearance", "Follows macOS, or stays light or dark") {
                        Picker("Appearance", selection: $model.theme) { ForEach(Theme.allCases) { Text($0.rawValue).tag($0) } }
                    }
                    line("Steam Web API key", model.sample ? "Not connected, these are sample games" : "Kept in the macOS Keychain") {
                        SmallButton(title: model.sample ? "Connect" : "Replace") { model.changeKey() }
                    }
                    if !model.sample {
                        line("Sign-in to the store", model.signedIn ? "The app can change your wishlist" : "Needed only to change your wishlist") {
                            SmallButton(title: model.signedIn ? "Sign out" : "Sign in") { model.signedIn ? model.signOut() : model.signIn() }
                        }
                    }
                    line("Global shortcut", "Shows and hides the app from anywhere") {
                        Picker("Global shortcut", selection: $model.hotKey) { ForEach(HotKey.Choice.allCases) { Text($0.rawValue).tag($0) } }
                    }
                    line("Store region", "Sets prices and currency") {
                        Picker("Store region", selection: $model.region) { ForEach(Self.regions, id: \.0) { Text($0.1).tag($0.0) } }
                    }
                    line("Start Steam quietly", "Its window stays closed when a game starts") {
                        Toggle("Start Steam quietly", isOn: $model.quietSteam).toggleStyle(.switch)
                    }
                    line("Open at login", "Starts together with your Mac") {
                        Toggle("Open at login", isOn: $model.atLogin).toggleStyle(.switch)
                    }
                    line("Password and Steam Guard", "Can be changed only in Steam itself", last: true) {
                        SmallButton(title: "Open Steam") { model.openSteamAccount() }
                    }
                }
                .labelsHidden()
                .card(padding: 0)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
        }
        .navigationTitle("Account")
    }

    private func number(_ value: Int, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            DotNumber(text: "\(value)", dot: 8, label: label)
            Text(label).foregroundStyle(.secondary).accessibilityHidden(true)
        }
    }

    private func line(_ title: String, _ note: String, last: Bool = false, @ViewBuilder control: () -> some View) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 20) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).font(.system(size: 15, weight: .semibold))
                    Text(note).foregroundStyle(.secondary)
                }
                Spacer(minLength: 8)
                control().fixedSize()
            }
            .frame(minHeight: 72)
            if !last { Divider() }
        }
        .padding(.horizontal, 22)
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
            DotPicture(image: .scene(seed: 6)).frame(height: 150)
            Text("Connect your library").font(.system(size: 28, weight: .bold))
            Text("Steam gives your games and achievements to apps that have your own free key. It stays in the Keychain of this Mac and goes only to Steam.")
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Web API key").fontWeight(.semibold)
                    Spacer()
                    Link("Get a key", destination: URL(string: "https://steamcommunity.com/dev/apikey")!)
                }
                SecureField("32 characters", text: $key)
            }
            VStack(alignment: .leading, spacing: 6) {
                Text("Steam account").fontWeight(.semibold)
                TextField("Link to your profile", text: $account)
                if let found, account == found.id {
                    Text("Found on this Mac: \(found.name)").font(.system(size: 12)).foregroundStyle(.secondary)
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
