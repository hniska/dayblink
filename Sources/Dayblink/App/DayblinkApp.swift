import SwiftUI

@main
struct DayblinkApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @AppStorage("showMenuBarIcon") private var showMenuBarIcon = true

    init() {
        // After "Restart Dayblink": use the launch arguments of the old process.
        AppRelauncher.applySavedArguments()
    }

    var body: some Scene {
        MenuBarExtra("Dayblink", systemImage: "calendar.day.timeline.left", isInserted: $showMenuBarIcon) {
            MenuBarMenu(appDelegate: appDelegate)
        }
        Settings {
            SettingsView(repository: AppEnvironment.shared.repository)
        }
    }
}
