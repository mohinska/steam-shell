import SwiftUI
import WebKit

/// Steam's own page for signing in, nothing of it is drawn or read by the app.
struct SignInView: View {
    let model: AppModel

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Image(systemName: "lock.fill").accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text("store.steampowered.com").fontWeight(.semibold)
                    Text(model.signInProblem ?? "Steam's own page. Tick “Remember me”, or it asks again tomorrow.")
                        .font(.system(size: 12))
                        .foregroundStyle(model.signInProblem == nil ? AnyShapeStyle(.secondary) : AnyShapeStyle(Look.last))
                }
                Spacer()
                SmallButton(title: "Cancel", keys: "Esc") { model.cancelSignIn() }
            }
            .padding(14)
            Divider()
            Page(web: model.session.web)
        }
        .frame(width: 900, height: 680)
    }

    private struct Page: NSViewRepresentable {
        let web: WKWebView
        func makeNSView(context: Context) -> WKWebView { web }
        func updateNSView(_ view: WKWebView, context: Context) {}
    }
}
