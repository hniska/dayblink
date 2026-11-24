import SwiftUI

struct MenuBarMenu: View {
    let appDelegate: AppDelegate

    var body: some View {
        Button("Show Agenda") { appDelegate.showPanel() }
        Button("Settings…") { appDelegate.openSettings() }
            .keyboardShortcut(",")
        Divider()
        Button("Restart Dayblink") { AppRelauncher.relaunch() }
        Button("Quit Dayblink") { NSApp.terminate(nil) }
            .keyboardShortcut("q")
    }
}
