import SwiftUI

@main
struct DayblinkApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @AppStorage("showMenuBarIcon") private var showMenuBarIcon = true

    var body: some Scene {
        MenuBarExtra("Dayblink", systemImage: "calendar.day.timeline.left", isInserted: $showMenuBarIcon) {
            MenuBarMenu(appDelegate: appDelegate)
        }
        Settings {
            SettingsView(repository: AppEnvironment.shared.repository)
        }
    }
}
