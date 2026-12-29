import Foundation
import Observation

/// The keys are written on the buttons only while ⌘ is held. A quick ⌘K shows nothing.
@Observable @MainActor
final class KeyHints {
    static let shared = KeyHints()

    private(set) var shown = false
    @ObservationIgnored private var waiting: Task<Void, Never>?
    @ObservationIgnored private let delay: Duration

    init(delay: Duration = .milliseconds(200)) { self.delay = delay }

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
