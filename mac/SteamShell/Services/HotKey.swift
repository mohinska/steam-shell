import AppKit
import Carbon.HIToolbox

/// One shortcut that works from any app. Uses the old Carbon call, because it needs no permission from the user.
final class HotKey {
    enum Choice: String, CaseIterable, Identifiable {
        case off = "Off", controlOptionS = "⌃⌥S", optionSpace = "⌥Space", commandShiftG = "⇧⌘G"
        var id: String { rawValue }

        fileprivate var codes: (key: Int, modifiers: Int)? {
            switch self {
            case .off: nil
            case .controlOptionS: (kVK_ANSI_S, controlKey | optionKey)
            case .optionSpace: (kVK_Space, optionKey)
            case .commandShiftG: (kVK_ANSI_G, cmdKey | shiftKey)
            }
        }
    }

    static let shared = HotKey()
    var action: () -> Void = {}
    private var registered: EventHotKeyRef?
    private var listening = false

    /// Returns false when another app already has the shortcut.
    @discardableResult
    func use(_ choice: Choice) -> Bool {
        if let registered { UnregisterEventHotKey(registered) }
        registered = nil
        guard let codes = choice.codes else { return true }
        listen()
        let id = EventHotKeyID(signature: 0x5353_484C, id: 1)
        return RegisterEventHotKey(UInt32(codes.key), UInt32(codes.modifiers), id, GetApplicationEventTarget(), 0, &registered) == noErr
    }

    private func listen() {
        guard !listening else { return }
        listening = true
        var kind = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, _, _ in
            DispatchQueue.main.async { HotKey.shared.action() }
            return noErr
        }, 1, &kind, nil, nil)
    }
}
