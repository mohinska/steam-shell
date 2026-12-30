import SwiftUI

@main
struct SteamShellApp: App {
    @NSApplicationDelegateAdaptor private var delegate: AppDelegate

    var body: some Scene {
        Window("Steam Shell", id: "main") {
            RootView(model: delegate.model)
                .environment(\.locale, Locale(identifier: "en_US"))
                .frame(minWidth: 860, minHeight: 600)
        }
        .defaultSize(width: 1280, height: 800)
        .windowStyle(.hiddenTitleBar)
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let model = AppModel()
    private var keys: Any?
    private var touches: Any?
    private var swipe = Swipe()

    func applicationDidFinishLaunching(_ notification: Notification) {
        // the tests of the logic run inside the app and need none of this
        if ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil { return }
        HotKey.shared.action = { [weak self] in self?.showOrHide() }
        model.start()
        if !SampleData.asked { Updates.shared.start() }
        keys = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .flagsChanged]) { [weak self] event in
            if event.type == .flagsChanged {
                KeyHints.shared.command(held: event.modifierFlags.contains(.command))
                return event
            }
            guard let self, let shortcut = Shortcut.of(self.press(event)) else { return event }
            return self.model.handle(shortcut) ? nil : event
        }
        touches = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { [weak self] event in
            if let self, self.leadsBack(event) { _ = self.model.handle(.back) }
            return event
        }
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        model.becameActive()
        Updates.shared.check()
    }

    // after ⌘Tab the key is let go in another app
    func applicationDidResignActive(_ notification: Notification) { KeyHints.shared.command(held: false) }

    // the global shortcut has to work with the window closed
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    private func leadsBack(_ event: NSEvent) -> Bool {
        let phase: Swipe.Phase
        if event.phase.contains(.began) {
            phase = .began
        } else if event.phase.contains(.changed) {
            phase = .moved
        } else if event.phase.contains(.ended) || event.phase.contains(.cancelled) {
            phase = .ended
        } else {
            return false // a mouse wheel, or the page gliding on after the fingers left
        }
        let way: CGFloat = event.isDirectionInvertedFromDevice ? 1 : -1 // "natural" scrolling on or off
        let allowed = phase == .began && !model.signingIn && model.profilePart == nil && !scrollsSideways(event)
        return swipe.isBack(phase, right: event.scrollingDeltaX * way, down: event.scrollingDeltaY * way, allowed: allowed)
    }

    /// The pointer is over a row, such as the photos, that can still go back to its beginning.
    private func scrollsSideways(_ event: NSEvent) -> Bool {
        var view = event.window?.contentView?.hitTest(event.locationInWindow)
        while let current = view {
            if let scroll = current as? NSScrollView, let content = scroll.documentView,
               content.frame.width > scroll.contentView.bounds.width + 1, scroll.contentView.bounds.minX > 1 { return true }
            view = current.superview
        }
        return false
    }

    private func press(_ event: NSEvent) -> Shortcut.Press {
        let flags = event.modifierFlags
        return Shortcut.Press(key: event.keyCode, command: flags.contains(.command), option: flags.contains(.option),
                              control: flags.contains(.control), shift: flags.contains(.shift),
                              typing: event.window?.firstResponder is NSTextView, panelOpen: model.panelOpen)
    }

    private func showOrHide() {
        let app = NSApplication.shared
        if app.isActive, app.keyWindow != nil { return app.hide(nil) }
        app.activate(ignoringOtherApps: true)
        app.windows.first { $0.canBecomeMain }?.makeKeyAndOrderFront(nil)
    }
}
