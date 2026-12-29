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

    func applicationDidFinishLaunching(_ notification: Notification) {
        // the tests of the logic run inside the app and need none of this
        if ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil { return }
        HotKey.shared.action = { [weak self] in self?.showOrHide() }
        model.start()
        keys = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .flagsChanged]) { [weak self] event in
            if event.type == .flagsChanged {
                KeyHints.shared.command(held: event.modifierFlags.contains(.command))
                return event
            }
            guard let self, let shortcut = Shortcut.of(self.press(event)) else { return event }
            return self.model.handle(shortcut) ? nil : event
        }
    }

    func applicationDidBecomeActive(_ notification: Notification) { model.becameActive() }

    // after ⌘Tab the key is let go in another app
    func applicationDidResignActive(_ notification: Notification) { KeyHints.shared.command(held: false) }

    // the global shortcut has to work with the window closed
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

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
