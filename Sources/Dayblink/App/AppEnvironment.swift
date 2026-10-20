import Foundation

/// Shared objects for the panel and the Settings window.
@MainActor
final class AppEnvironment {
    static let shared = AppEnvironment()

    let repository: any AgendaRepository
    let agenda: AgendaViewModel

    private init(defaults: UserDefaults = .standard) {
        // Until Milestone 4 the mock repository is the default.
        let repository = MockAgendaRepository(defaults: defaults)
        self.repository = repository
        agenda = AgendaViewModel(repository: repository)
        agenda.settings = {
            AgendaSettings(showUndatedTasks: defaults.object(forKey: PreferenceKey.showUndatedTasks) as? Bool ?? true)
        }
        agenda.keepsDayAfterTimeout = { defaults.string(forKey: PreferenceKey.startupView) == StartupView.lastDay.rawValue }
    }
}

enum PreferenceKey {
    static let showMenuBarIcon = "showMenuBarIcon"
    static let showUndatedTasks = "showUndatedTasks"
    static let startupView = "startupView"
    static let lastTaskListID = "lastTaskListID"
}

enum StartupView: String, CaseIterable, Identifiable {
    case today
    case lastDay

    var id: String { rawValue }

    var title: String {
        switch self {
        case .today: "Today"
        case .lastDay: "Last viewed day"
        }
    }
}
