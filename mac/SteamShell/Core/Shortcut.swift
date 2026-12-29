import Foundation

/// What a key press means. Keys are told apart by their place on the keyboard, not by the letter,
/// so everything works in the Ukrainian layout too.
enum Shortcut: Equatable {
    case panel, library, store, account
    case up, down, open, play, achievements, back, refresh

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
        static let a: UInt16 = 0, r: UInt16 = 15, one: UInt16 = 18, two: UInt16 = 19, three: UInt16 = 20
        static let enter: Set<UInt16> = [36, 76]
        static let j: UInt16 = 38, k: UInt16 = 40, escape: UInt16 = 53, down: UInt16 = 125, up: UInt16 = 126
    }

    static func of(_ press: Press) -> Shortcut? {
        if press.control || press.shift { return nil }
        if press.command {
            if press.option { return nil }
            switch press.key {
            case Key.k: return .panel
            case Key.one: return .library
            case Key.two: return .store
            case Key.three: return .account
            case Key.r: return .refresh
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
        case Key.a: return .achievements
        case Key.escape: return .back
        case let key where Key.enter.contains(key): return .open
        default: return nil
        }
    }
}
