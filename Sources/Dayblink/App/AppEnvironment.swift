import Foundation

/// Shared objects for the panel and the Settings window.
@MainActor
final class AppEnvironment {
    static let shared = AppEnvironment()

    let repository: any AgendaRepository
    let agenda: AgendaViewModel
    private var connectivity: Connectivity?

    private init(defaults: UserDefaults = .standard) {
        let repository: any AgendaRepository
        // Unit tests run inside the app: do not touch the real Keychain or cache.
        let isUnitTestHost = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
        if defaults.bool(forKey: "useMockData") || isUnitTestHost {
            repository = MockAgendaRepository(defaults: defaults)
        } else {
            repository = Self.makeLiveRepository(&connectivity)
        }
        self.repository = repository
        agenda = AgendaViewModel(repository: repository)
        agenda.settings = {
            AgendaSettings(showUndatedTasks: defaults.object(forKey: PreferenceKey.showUndatedTasks) as? Bool ?? true)
        }
        agenda.keepsDayAfterTimeout = { defaults.string(forKey: PreferenceKey.startupView) == StartupView.lastDay.rawValue }
    }

    private static func makeLiveRepository(_ connectivity: inout Connectivity?) -> any AgendaRepository {
        let auth = GoogleAuthService(config: .fromBundle(), store: AuthStateStore())
        let client = GoogleAPIClient(auth: auth)
        let calendarService = CalendarService(client: client)
        let tasksService = TasksService(client: client)
        let monitor = Connectivity()
        monitor.start()
        connectivity = monitor
        do {
            let store = try LocalStore.make()
            let coordinator = SyncCoordinator(
                calendarService: calendarService, tasksService: tasksService, store: store,
                isOnline: { monitor.isOnline }
            )
            let repository = LiveAgendaRepository(
                auth: auth, store: store, coordinator: coordinator, tasksService: tasksService,
                isOnline: { monitor.isOnline }
            )
            monitor.onChange = { online in
                if online { Task { @MainActor in await repository.refresh() } }
            }
            return repository
        } catch {
            // The cache cannot open: fall back to mock data instead of a crash.
            return MockAgendaRepository(scenario: .error)
        }
    }
}

enum PreferenceKey {
    static let showMenuBarIcon = "showMenuBarIcon"
    static let showUndatedTasks = "showUndatedTasks"
    static let startupView = "startupView"
    static let lastTaskListID = "lastTaskListID"
    static let panelPositions = "panelPositions"
    static let showMonthCalendar = "showMonthCalendar"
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
