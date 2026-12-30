import SwiftUI

/// Appears in the corner when there is a new version; one press installs it and opens the app again.
struct UpdateBanner: View {
    private let updates = Updates.shared

    var body: some View {
        VStack {
            if updates.state != .none {
                HStack(spacing: 12) {
                    switch updates.state {
                    case .none: EmptyView()
                    case .ready:
                        Text("A new version is ready").fontWeight(.semibold)
                        SmallButton(title: "Later") { updates.later() }
                        SmallButton(title: "Update", on: true) { updates.install() }
                    case .working(let share):
                        Text("Updating").fontWeight(.semibold)
                        ProgressView(value: share).frame(width: 140)
                    case .failed:
                        Text("The update did not work").fontWeight(.semibold)
                        SmallButton(title: "Later") { updates.later() }
                        SmallButton(title: "Try again", on: true) { updates.install() }
                    }
                }
                .padding(.leading, 16)
                .padding(.trailing, 10)
                .frame(height: 50)
                .background(.regularMaterial, in: .rect(cornerRadius: Look.corner))
                .overlay { RoundedRectangle(cornerRadius: Look.corner).strokeBorder(.separator) }
                .shadow(color: .black.opacity(0.2), radius: 14, y: 6)
                .padding(20)
                .transition(.opacity.combined(with: .move(edge: .bottom)))
            }
        }
        .springy(updates.state == .none)
    }
}
