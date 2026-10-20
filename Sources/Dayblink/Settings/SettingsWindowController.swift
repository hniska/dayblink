import AppKit
import SwiftUI

/// Owns the Settings window. A SwiftUI `Settings` scene cannot be opened reliably from AppKit
/// on macOS 14+ (`showSettingsWindow:` is not supported), so Dayblink hosts the view itself.
@MainActor
final class SettingsWindowController {
    private var window: NSWindow?

    func show(repository: any AgendaRepository) {
        if window == nil {
            let window = NSWindow(contentViewController: NSHostingController(rootView: SettingsView(repository: repository)))
            window.title = "Dayblink Settings"
            window.styleMask = [.titled, .closable]
            window.isReleasedWhenClosed = false
            window.setAccessibilityIdentifier("settingsWindow")
            window.center()
            self.window = window
        }
        // Settings is the only case where Dayblink becomes the active app.
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }
}
