import Foundation

/// What a key press means. Keys are told apart by their place on the keyboard, not by the letter,
/// so everything works in the Ukrainian layout too.
enum Shortcut: Equatable {
    case panel, library, discover, account
    case up, down, left, right, open, play, achievements, wish, back, refresh, sidebar

    struct Press {
        var key: UInt16
        var command = false
        var option = false
        var control = false
        var shift = false
        /// a text field has the keyboard
        var typing = false
        var panelOpen = false
    }

    private enum Key {
        static let a: UInt16 = 0, b: UInt16 = 11, r: UInt16 = 15, one: UInt16 = 18, two: UInt16 = 19, three: UInt16 = 20
        static let enter: Set<UInt16> = [36, 76]
        static let h: UInt16 = 4, l: UInt16 = 37, left: UInt16 = 123, right: UInt16 = 124, w: UInt16 = 13
        static let j: UInt16 = 38, k: UInt16 = 40, escape: UInt16 = 53, down: UInt16 = 125, up: UInt16 = 126
    }

    static func of(_ press: Press) -> Shortcut? {
        if press.control || press.shift { return nil }
        if press.command {
            if press.option { return nil }
            switch press.key {
            case Key.k: return .panel
            case Key.one: return .library
            case Key.two: return .discover
            case Key.three: return .account
            case Key.r: return .refresh
            case Key.b: return .sidebar
            case let key where Key.enter.contains(key): return .play
            default: return nil
            }
        }
        if press.panelOpen {
            switch press.key {
            case Key.down: return .down
            case Key.up: return .up
            case Key.escape: return .back
            case let key where Key.enter.contains(key): return press.option ? .achievements : .open
            default: return nil
            }
        }
        if press.typing || press.option { return nil }
        switch press.key {
        case Key.j, Key.down: return .down
        case Key.k, Key.up: return .up
        case Key.h, Key.left: return .left
        case Key.l, Key.right: return .right
        case Key.a: return .achievements
        case Key.w: return .wish
        case Key.escape: return .back
        case let key where Key.enter.contains(key): return .open
        default: return nil
        }
    }
}
