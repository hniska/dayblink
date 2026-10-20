import AppKit
import Foundation
import Observation
import OSLog

private let log = Logger(subsystem: "se.niska.dayblink", category: "repository")

/// Google data through LocalStore + SyncCoordinator. The cache is shown at once; the network never blocks the UI.
@MainActor
@Observable
final class LiveAgendaRepository: AgendaRepository {
    private(set) var hasLoaded = false
    private(set) var events: [AgendaEvent] = []
    private(set) var tasks: [AgendaTask] = []
    private(set) var calendars: [CalendarSource] = []
    private(set) var taskLists: [TaskListSource] = []
    private(set) var syncStatus: SyncStatus = .idle(lastSuccess: nil)
    private(set) var account: AccountStatus

    @ObservationIgnored private let auth: GoogleAuthService
    @ObservationIgnored private let store: LocalStore
    @ObservationIgnored private let coordinator: SyncCoordinator
    @ObservationIgnored private let tasksService: TasksService
    @ObservationIgnored private let isOnline: () -> Bool
    @ObservationIgnored private let clock: () -> Date
    @ObservationIgnored private var lastAttempt: Date?
    @ObservationIgnored private var lastPanelUse: Date?
    @ObservationIgnored private var requestedDay: AgendaDay?
    @ObservationIgnored private var dayTask: Task<Void, Never>?
    @ObservationIgnored private var refreshTask: Task<Void, Never>?
    @ObservationIgnored private var timer: Task<Void, Never>?
    @ObservationIgnored private var observers: [NSObjectProtocol] = []

    init(
        auth: GoogleAuthService,
        store: LocalStore,
        coordinator: SyncCoordinator,
        tasksService: TasksService,
        isOnline: @escaping () -> Bool = { true },
        clock: @escaping () -> Date = Date.init
    ) {
        self.auth = auth
        self.store = store
        self.coordinator = coordinator
        self.tasksService = tasksService
        self.isOnline = isOnline
        self.clock = clock
        account = auth.currentState
        auth.onStateChange = { [weak self] state in self?.authStateChanged(state) }
        auth.onSignedOut = { [weak self] in await self?.clearCache() }
    }

    // MARK: - Lifecycle

    /// Loads the cache first (no network), then refreshes in the background.
    func start() {
        Task {
            await reload()
            if case .signedIn = account { await refreshNow() }
        }
        startTimer()
        observeSystemEvents()
    }

    /// Loads the cache. Usable for tests without timers or observers.
    func reload() async {
        do {
            let data = try await store.load()
            events = data.events
            tasks = data.tasks
            calendars = data.calendars
            taskLists = data.taskLists
            let hasCache = !data.calendars.isEmpty || !data.taskLists.isEmpty
            if hasCache || !isSignedIn { hasLoaded = true }
            if case .idle = syncStatus { syncStatus = .idle(lastSuccess: data.lastSuccess) }
        } catch {
            log.error("Could not load the cache: \(error.localizedDescription, privacy: .public)")
            hasLoaded = true
        }
    }

    private var isSignedIn: Bool {
        if case .signedIn = account { return true }
        return false
    }

    func panelDidOpen() {
        lastPanelUse = clock()
        if RefreshPolicy.shouldRefreshOnOpen(lastSuccess: syncStatus.lastSuccess, now: clock()) {
            refreshInBackground()
        }
    }

    func ensureLoaded(for day: AgendaDay) {
        requestedDay = day
        guard isSignedIn else { return }
        // Cancel the request for the previous day when the user moves on.
        dayTask?.cancel()
        dayTask = Task {
            let outcome = await coordinator.ensureLoaded(day: day)
            guard !Task.isCancelled else { return }
            if outcome == .success { await reload() }
        }
    }

    func refresh() async {
        await refreshNow()
    }

    private func refreshInBackground() {
        guard refreshTask == nil else { return }
        refreshTask = Task {
            await refreshNow()
            refreshTask = nil
        }
    }

    private func refreshNow() async {
        guard isSignedIn else { return }
        guard isOnline() else {
            syncStatus = .offline(lastSuccess: syncStatus.lastSuccess)
            return
        }
        let last = syncStatus.lastSuccess
        syncStatus = .syncing(lastSuccess: last)
        lastAttempt = clock()
        let outcome = await coordinator.refresh(selectedDay: requestedDay)
        await reload()
        hasLoaded = true
        switch outcome {
        case .success, .unchanged: syncStatus = .idle(lastSuccess: clock())
        case .offline: syncStatus = .offline(lastSuccess: last)
        case .signedOut: syncStatus = .idle(lastSuccess: last)
        case let .failed(message): syncStatus = .failed(message: message, lastSuccess: last)
        }
    }

    private func startTimer() {
        timer?.cancel()
        timer = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(60))
                guard let self else { return }
                if RefreshPolicy.isDue(lastAttempt: self.lastAttempt, lastPanelUse: self.lastPanelUse, now: self.clock()) {
                    self.refreshInBackground()
                }
            }
        }
    }

    private func observeSystemEvents() {
        let refresh: @Sendable (Notification) -> Void = { [weak self] _ in
            Task { @MainActor in self?.refreshInBackground() }
        }
        observers.append(NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main, using: refresh))
        for name in [Notification.Name.NSSystemTimeZoneDidChange, .NSCalendarDayChanged] {
            observers.append(NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main, using: refresh))
        }
    }

    // MARK: - Account

    private func authStateChanged(_ state: AccountStatus) {
        let wasSignedIn = isSignedIn
        account = state
        if case .signedIn = state, !wasSignedIn {
            refreshInBackground()
        }
    }

    func signIn() async throws {
        try await auth.signIn()
    }

    func signOut() async {
        do { try await auth.signOut() } catch {
            log.error("Sign-out failed: \(error.localizedDescription, privacy: .public)")
            await clearCache()
        }
    }

    private func clearCache() async {
        try? await store.deleteAll()
        events = []
        tasks = []
        calendars = []
        taskLists = []
        syncStatus = .idle(lastSuccess: nil)
        hasLoaded = true
    }

    // MARK: - Sources

    func setCalendar(_ id: String, selected: Bool) {
        Task {
            try? await store.setSelected(.calendar, id: id, selected: selected)
            await reload()
            if selected, let day = requestedDay { ensureLoaded(for: day) }
        }
    }

    func setTaskList(_ id: String, selected: Bool) {
        Task {
            try? await store.setSelected(.taskList, id: id, selected: selected)
            await reload()
            if selected { refreshInBackground() }
        }
    }

    // MARK: - Task actions

    /// Optimistic change with rollback. Offline: no request, the change is refused.
    func setCompleted(_ completed: Bool, taskID: String) async throws {
        guard isOnline() else { throw RepositoryError(message: "Offline – changes are disabled") }
        guard let task = tasks.first(where: { $0.id == taskID }) else { return }
        let changeID = try await store.beginChange(completed ? .complete : .uncomplete, task: task, now: clock())
        await reload()
        do {
            let server = try await tasksService.setCompleted(completed, taskID: task.id, listID: task.listId)
            try await store.finishChange(changeID, serverTask: server)
            await reload()
        } catch {
            try? await store.rollbackChange(changeID)
            await reload()
            throw RepositoryError(message: "Could not update “\(task.title)”. \(error.localizedDescription)")
        }
    }

    /// Shows the task at once with a temporary id, then replaces it with the server task.
    func addTask(title: String, listID: String, due: DateComponents?) async throws {
        guard isOnline() else { throw RepositoryError(message: "Offline – changes are disabled") }
        let temp = AgendaTask(
            id: "local-\(UUID().uuidString)", listId: listID, title: title, notes: nil, due: due,
            status: .needsAction, completedAt: nil, position: nil, parentId: nil, url: nil
        )
        let changeID = try await store.beginChange(.insert, task: temp, now: clock())
        await reload()
        do {
            let server = try await tasksService.insert(title: title, listID: listID, due: due)
            try await store.finishChange(changeID, serverTask: server)
            await reload()
        } catch {
            try? await store.rollbackChange(changeID)
            await reload()
            throw RepositoryError(message: "Could not add “\(title)”. \(error.localizedDescription)")
        }
    }
}
