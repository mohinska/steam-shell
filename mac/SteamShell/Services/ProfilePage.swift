import AppKit
import UniformTypeIdentifiers
import WebKit

/// Steam has no way for an app to change a name or a picture, so its own page for it is shown.
/// The sign-in is the same as in `SteamSession`: both use the web storage of this app.
@MainActor
final class ProfilePage: NSObject {
    enum Part: String, CaseIterable {
        case info = "Name and details", avatar = "Picture"
        var path: String { self == .info ? "info" : "avatar" }
    }

    let web: WKWebView

    override init() {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()
        web = WKWebView(frame: .zero, configuration: config)
        super.init()
        web.navigationDelegate = self
        web.uiDelegate = self
    }

    /// With a remembered sign-in Steam first renews it and then leads to the page; without one it asks to sign in there.
    func open(_ part: Part, of account: String, remembered: Bool) {
        web.load(URLRequest(url: Self.address(part, of: account, remembered: remembered)))
    }

    static func address(_ part: Part, of account: String, remembered: Bool) -> URL {
        let page = URL(string: "https://steamcommunity.com/profiles/\(account)/edit/\(part.path)")!
        guard remembered else { return page }
        let whole = page.absoluteString.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? ""
        return URL(string: "https://login.steampowered.com/jwt/refresh?redir=" + whole) ?? page
    }

    func close() {
        web.stopLoading()
        web.loadHTMLString("", baseURL: nil)
    }
}

extension ProfilePage: WKNavigationDelegate {
    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction) async -> WKNavigationActionPolicy {
        SteamSession.allows(action) ? .allow : .cancel
    }
}

extension ProfilePage: WKUIDelegate {
    /// "Upload your avatar" does nothing in a web view until the app shows the window for choosing a file.
    func webView(_ webView: WKWebView, runOpenPanelWith parameters: WKOpenPanelParameters, initiatedByFrame frame: WKFrameInfo) async -> [URL]? {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        panel.allowsMultipleSelection = parameters.allowsMultipleSelection
        return panel.runModal() == .OK ? panel.urls : nil
    }
}
