import Foundation
import WebKit

/// The sign-in to the store, needed only to change the wishlist. The person signs in on Steam's own page in a web view;
/// the app never sees the password. The cookies stay in the web storage of this app and are sent only to the store.
@MainActor
final class SteamSession: NSObject {
    private static let store = URL(string: "https://store.steampowered.com")!
    private static let renewal = URL(string: "https://login.steampowered.com/jwt/refresh?redir=https%3A%2F%2Fstore.steampowered.com%2Fabout%2F")!
    static let page = URL(string: "https://store.steampowered.com/login/?redir=about%2F")!

    let web: WKWebView
    /// called with the account when somebody has signed in
    var signedIn: (String) -> Void = { _ in }
    private var watching = false
    /// the numbers of the studios that are followed; they come together with the wishlist
    private(set) var followed: [Int]?

    override init() {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()
        web = WKWebView(frame: .zero, configuration: config)
        super.init()
        web.navigationDelegate = self
        config.websiteDataStore.httpCookieStore.add(self)
    }

    func openPage() {
        watching = true
        web.load(URLRequest(url: Self.page))
    }

    func closePage() {
        watching = false
        web.stopLoading()
        web.loadHTMLString("", baseURL: nil)
    }

    /// Somebody signed in before, and Steam still remembers it.
    func remembered() async -> Bool {
        let cookies = await cookies()
        return Self.valid(cookies) != nil || cookies.contains { $0.name == "steamRefresh_steam" }
    }

    func signOut() async {
        let data = web.configuration.websiteDataStore, types = WKWebsiteDataStore.allWebsiteDataTypes()
        let records = await data.dataRecords(ofTypes: types).filter { $0.displayName.contains("steam") }
        await data.removeData(ofTypes: types, for: records)
    }

    func wishlist() async throws -> [Int] {
        let (account, cookie, _) = try await login()
        var url = Self.store.appending(path: "dynamicstore/userdata/")
        url.append(queryItems: [URLQueryItem(name: "id", value: account), URLQueryItem(name: "v", value: "\(Int(Date.now.timeIntervalSince1970))")])
        var request = URLRequest(url: url)
        request.setValue(cookie, forHTTPHeaderField: "Cookie")
        struct Answer: Decodable { let rgWishlist: [Int] }
        let data = try await Web.data(request)
        followed = Self.readFollowed(data)
        return try JSONDecoder().decode(Answer.self, from: data).rgWishlist
    }

    static func readFollowed(_ data: Data) -> [Int]? {
        struct Answer: Decodable { let rgCreatorsFollowed: [Int] }
        return try? JSONDecoder().decode(Answer.self, from: data).rgCreatorsFollowed
    }

    func change(_ id: Int, add: Bool) async throws {
        let (_, cookie, session) = try await login()
        var request = URLRequest(url: Self.store.appending(path: add ? "api/addtowishlist" : "api/removefromwishlist"))
        request.httpMethod = "POST"
        request.setValue(cookie, forHTTPHeaderField: "Cookie")
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.setValue("https://store.steampowered.com", forHTTPHeaderField: "Origin")
        request.setValue("https://store.steampowered.com/app/\(id)/", forHTTPHeaderField: "Referer")
        request.httpBody = Data("sessionid=\(session)&appid=\(id)".utf8)
        guard Self.accepted(try await Web.data(request)) else { throw APIError.unreadable }
    }

    static func accepted(_ data: Data) -> Bool {
        guard let answer = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return false }
        return (answer["success"] as? NSNumber)?.intValue == 1
    }

    // MARK: cookies

    /// The account, the header with its cookies, and the number that Steam wants to see twice.
    private func login() async throws -> (account: String, cookie: String, session: String) {
        var found = Self.valid(await cookies())
        if found == nil, await remembered() {
            await renew()
            found = Self.valid(await cookies())
        }
        guard let found else { throw APIError.signedOut }
        let session = UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased().prefix(24)
        return (found.account, "steamLoginSecure=\(found.value); sessionid=\(session)", String(session))
    }

    /// The sign-in lasts a day. Steam gives a new one when a browser that it remembers comes by.
    private func renew() async {
        web.load(URLRequest(url: Self.renewal))
        for _ in 0..<40 {
            try? await Task.sleep(for: .milliseconds(250))
            if Self.valid(await cookies()) != nil { break }
        }
        web.stopLoading()
    }

    private func cookies() async -> [HTTPCookie] { await web.configuration.websiteDataStore.httpCookieStore.allCookies() }

    private static func valid(_ cookies: [HTTPCookie]) -> (account: String, value: String)? {
        for cookie in cookies where cookie.name == "steamLoginSecure" && cookie.domain.hasSuffix("store.steampowered.com") {
            if let session = SessionCookie(cookie.value), session.works() { return (session.account, cookie.value) }
        }
        return nil
    }

    private func look() async {
        guard watching, let found = Self.valid(await cookies()), watching else { return }
        watching = false
        signedIn(found.account)
    }
}

extension SteamSession: WKHTTPCookieStoreObserver {
    nonisolated func cookiesDidChange(in cookieStore: WKHTTPCookieStore) { Task { @MainActor in await look() } }
}

extension SteamSession: WKNavigationDelegate {
    /// The window for signing in shows nothing but Steam.
    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction) async -> WKNavigationActionPolicy {
        Self.allows(action) ? .allow : .cancel
    }

    static func allows(_ action: WKNavigationAction) -> Bool {
        guard action.targetFrame?.isMainFrame != false, let url = action.request.url, url.scheme != "about" else { return true }
        let host = url.host() ?? ""
        let ours = ["steampowered.com", "steamcommunity.com"].contains { host == $0 || host.hasSuffix("." + $0) }
        return ours && url.scheme == "https"
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) { Task { await look() } }
}
