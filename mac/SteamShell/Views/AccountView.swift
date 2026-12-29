import SwiftUI

struct AccountView: View {
    @Bindable var model: AppModel
    @Environment(\.colorScheme) private var scheme
    /// of every button and menu here
    private static let wide: CGFloat = 170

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
                    line("Dark theme") { toggle("Dark theme", Binding(get: { scheme == .dark }, set: { model.use(dark: $0) })) }
                    line("Hide Steam when a game starts") { toggle("Hide Steam when a game starts", $model.quietSteam) }
                    line("Open at login") { toggle("Open at login", $model.atLogin) }
                    line("Global shortcut") {
                        ChoiceButton(title: "Global shortcut", options: HotKey.Choice.allCases.map { ($0, $0.rawValue) }, chosen: $model.hotKey, width: Self.wide)
                    }
                    line("Store region") {
                        ChoiceButton(title: "Store region", options: StoreRegion.all.map { ($0.id, $0.label) }, chosen: $model.region, width: Self.wide)
                    }
                    line("Steam Web API key") {
                        SmallButton(title: model.sample ? "Connect" : "Replace", width: Self.wide) { model.changeKey() }
                    }
                    if !model.sample {
                        line("Sign-in for the wishlist") {
                            SmallButton(title: model.signedIn ? "Sign out" : "Sign in", width: Self.wide) { model.signedIn ? model.signOut() : model.signIn() }
                        }
                    }
                    line("Password and Steam Guard", last: true) {
                        SmallButton(title: "Open Steam", width: Self.wide) { model.openSteamAccount() }
                    }
                }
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

    private func toggle(_ title: String, _ on: Binding<Bool>) -> some View {
        Toggle(title, isOn: on).toggleStyle(.switch).controlSize(.small).labelsHidden()
    }

    private func line(_ title: String, last: Bool = false, @ViewBuilder control: () -> some View) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 20) {
                Text(title).font(.system(size: 14, weight: .medium))
                Spacer(minLength: 8)
                control()
            }
            .frame(height: 50)
            if !last { Divider() }
        }
        .padding(.horizontal, 20)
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
