import Foundation
import Observation

/// "⌘K" is two keys, "Esc" is one.
enum KeyNames {
    static func split(_ keys: String) -> [String] {
        var caps: [String] = []
        var name = ""
        for sign in keys {
            guard "⌘⌥⌃⇧←→↑↓↩".contains(sign) else {
                name.append(sign)
                continue
            }
            if !name.isEmpty { caps.append(name) }
            name = ""
            caps.append(String(sign))
        }
        return name.isEmpty ? caps : caps + [name]
    }
}

/// The keys are written on the buttons only while ⌘ is held. A quick ⌘K shows nothing.
@Observable @MainActor
final class KeyHints {
    static let shared = KeyHints()

    private(set) var shown = false
    @ObservationIgnored private var waiting: Task<Void, Never>?
    @ObservationIgnored private let delay: Duration

    init(delay: Duration = .milliseconds(80)) { self.delay = delay }

    func command(held: Bool) {
        guard held else {
            waiting?.cancel()
            waiting = nil
            shown = false
            return
        }
        guard !shown, waiting == nil else { return }
        waiting = Task { [delay] in
            try? await Task.sleep(for: delay)
            if !Task.isCancelled { shown = true }
        }
    }
}
