import Foundation

/// Two fingers that go to the right on the trackpad lead back, once for every touch.
struct Swipe {
    enum Phase { case began, moved, ended }

    private var across: CGFloat = 0
    private var along: CGFloat = 0
    private var live = false

    /// `right` and `down` are the ways of the fingers. True when the swipe is long enough and clearly sideways.
    mutating func isBack(_ phase: Phase, right: CGFloat, down: CGFloat, allowed: Bool = true) -> Bool {
        if phase == .began { (across, along, live) = (0, 0, allowed) }
        guard live else { return false }
        across += right
        along += abs(down)
        if phase == .ended { live = false }
        // a page that is being scrolled does not turn into a swipe
        if along > 30, along > abs(across) { live = false; return false }
        guard across > 80, across > along * 2 else { return false }
        live = false
        return true
    }
}
