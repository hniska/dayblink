import KeyboardShortcuts
import SwiftUI

struct GeneralSection: View {
    @AppStorage(PreferenceKey.showMenuBarIcon) private var showMenuBarIcon = true
    @AppStorage(PreferenceKey.showUndatedTasks) private var showUndatedTasks = true
    @AppStorage(PreferenceKey.showMonthCalendar) private var showMonthCalendar = true
    @AppStorage(PreferenceKey.startupView) private var startupView = StartupView.today
    @State private var launchAtLogin = LaunchAtLogin.isEnabled
    @State private var launchError: String?

    var body: some View {
        Form {
            KeyboardShortcuts.Recorder("Show agenda:", name: .togglePanel)
            Toggle("Launch at login", isOn: $launchAtLogin)
                .onChange(of: launchAtLogin) { _, enabled in
                    do {
                        try LaunchAtLogin.set(enabled)
                        launchError = nil
                    } catch {
                        launchError = error.localizedDescription
                        launchAtLogin = LaunchAtLogin.isEnabled
                    }
                }
            if let launchError {
                Text(launchError).foregroundStyle(.red).font(.callout)
            }
            Toggle("Show menu bar icon", isOn: $showMenuBarIcon)
            Picker("After 10 minutes hidden, show:", selection: $startupView) {
                ForEach(StartupView.allCases) { Text($0.title).tag($0) }
            }
            Toggle("Show month calendar", isOn: $showMonthCalendar)
            Toggle("Show undated tasks (Inbox)", isOn: $showUndatedTasks)
            LabeledContent("Agenda position:") {
                Button("Reset") { PanelPositionStore.standard.reset() }
                    .help("Show the agenda at the default position again")
                    .accessibilityIdentifier("resetPanelPosition")
            }
        }
        .formStyle(.grouped)
    }
}
