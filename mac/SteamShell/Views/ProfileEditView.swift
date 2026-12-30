import SwiftUI
import WebKit

/// Steam's own page for the name and the picture. The ticket is new as soon as it closes.
struct ProfileEditView: View {
    let model: AppModel

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                ForEach(ProfilePage.Part.allCases, id: \.self) { part in
                    SmallButton(title: part.rawValue, on: part == model.profilePart) { model.editProfile(part) }
                }
                Spacer()
                Text("Press Save on the page").font(.system(size: 12)).foregroundStyle(.secondary).padding(.trailing, 6)
                SmallButton(title: "Done", keys: "Esc") { model.closeProfile() }
            }
            .padding(14)
            Divider()
            Page(web: model.profilePage.web)
        }
        .frame(width: 980, height: 700)
    }

    private struct Page: NSViewRepresentable {
        let web: WKWebView
        func makeNSView(context: Context) -> WKWebView { web }
        func updateNSView(_ view: WKWebView, context: Context) {}
    }
}
