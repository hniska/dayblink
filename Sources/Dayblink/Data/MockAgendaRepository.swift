import Foundation
import Observation

/// Realistic data around "now" for UI work and UI tests. Launch argument `-useMockData YES`.
///
/// Options (launch arguments):
/// - `-mockScenario normal|empty|signedOut|loading|offline|error`
/// - `-mockFailActions YES` — complete and add fail, to test rollback.
@MainActor
@Observable
final class MockAgendaRepository: AgendaRepository {
    enum Scenario: String {
        case normal, empty, signedOut, loading, offline, error
    }

    private(set) var hasLoaded = false
    private(set) var events: [AgendaEvent] = []
    private(set) var tasks: [AgendaTask] = []
    private(set) var calendars: [CalendarSource] = []
    private(set) var taskLists: [TaskListSource] = []
    private(set) var syncStatus: SyncStatus = .idle(lastSuccess: nil)
    private(set) var account: AccountStatus = .signedIn(email: "you@example.com")

    private let scenario: Scenario
    private let failActions: Bool
    private let calendar: Calendar
    private let now: () -> Date
    private var nextID = 1

    init(
        scenario: Scenario = .normal,
        failActions: Bool = false,
        calendar: Calendar = .current,
        now: @escaping () -> Date = Date.init
    ) {
        self.scenario = scenario
        self.failActions = failActions
        self.calendar = calendar
        self.now = now
    }

    convenience init(defaults: UserDefaults) {
        self.init(
            scenario: Scenario(rawValue: defaults.string(forKey: "mockScenario") ?? "") ?? .normal,
            failActions: defaults.bool(forKey: "mockFailActions")
        )
    }

    func start() {
        switch scenario {
        case .loading:
            return
        case .signedOut:
            account = .signedOut(.never)
            hasLoaded = true
            return
        case .empty:
            calendars = Self.calendarSources
            taskLists = Self.listSources
        default:
            calendars = Self.calendarSources
            taskLists = Self.listSources
            events = makeEvents()
            tasks = makeTasks()
        }
        hasLoaded = true
        let synced = now().addingTimeInterval(-120)
        switch scenario {
        case .offline: syncStatus = .offline(lastSuccess: synced)
        case .error: syncStatus = .failed(message: "Google had a temporary problem (HTTP 503). Try again.", lastSuccess: synced)
        default: syncStatus = .idle(lastSuccess: synced)
        }
    }

    func ensureLoaded(for day: AgendaDay) {}

    func panelDidOpen() {}

    func refresh() async {
        guard hasLoaded, scenario != .offline, scenario != .signedOut else { return }
        let last = syncStatus.lastSuccess
        syncStatus = .syncing(lastSuccess: last)
        try? await Task.sleep(for: .milliseconds(300))
        syncStatus = scenario == .error
            ? .failed(message: "Google had a temporary problem (HTTP 503). Try again.", lastSuccess: last)
            : .idle(lastSuccess: now())
    }

    func setCompleted(_ completed: Bool, taskID: String) async throws {
        guard let i = tasks.firstIndex(where: { $0.id == taskID }) else { return }
        let old = tasks[i]
        tasks[i].status = completed ? .completed : .needsAction
        tasks[i].completedAt = completed ? now() : nil
        try await Task.sleep(for: .milliseconds(150))
        if failActions {
            if let j = tasks.firstIndex(where: { $0.id == taskID }) { tasks[j] = old }
            throw RepositoryError(message: "Could not update “\(old.title)”.")
        }
    }

    func addTask(title: String, listID: String, due: DateComponents?) async throws {
        let id = "new-\(nextID)"
        nextID += 1
        tasks.append(AgendaTask(
            id: id, listId: listID, title: title, notes: nil, due: due, status: .needsAction,
            completedAt: nil, position: "zzz-\(id)", parentId: nil, url: nil
        ))
        try await Task.sleep(for: .milliseconds(150))
        if failActions {
            tasks.removeAll { $0.id == id }
            throw RepositoryError(message: "Could not add “\(title)”.")
        }
    }

    func setCalendar(_ id: String, selected: Bool) {
        if let i = calendars.firstIndex(where: { $0.id == id }) { calendars[i].isSelected = selected }
    }

    func setTaskList(_ id: String, selected: Bool) {
        if let i = taskLists.firstIndex(where: { $0.id == id }) { taskLists[i].isSelected = selected }
    }

    func signIn() async throws {
        account = .signedIn(email: "you@example.com")
    }

    func signOut() async {
        account = .signedOut(.never)
        events = []
        tasks = []
    }

    // MARK: - Data

    static let calendarSources = [
        CalendarSource(id: "work", name: "Work", color: "#7BA7D9", isPrimary: true, isSelected: true),
        CalendarSource(id: "personal", name: "Personal", color: "#8FBF8F", isPrimary: false, isSelected: true),
        CalendarSource(id: "holidays", name: "Holidays", color: "#D9A77B", isPrimary: false, isSelected: true),
    ]

    static let listSources = [
        TaskListSource(id: "inbox", name: "My Tasks", isSelected: true),
        TaskListSource(id: "work", name: "Work", isSelected: true),
    ]

    private func at(_ dayOffset: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        let day = AgendaDay.today(calendar: calendar, now: now()).adding(days: dayOffset)
        return calendar.date(byAdding: DateComponents(hour: hour, minute: minute), to: day.start)!
    }

    private func event(
        _ id: String, _ title: String, _ start: Date, minutes: Int, calendar cal: String,
        location: String? = nil
    ) -> AgendaEvent {
        let source = Self.calendarSources.first { $0.id == cal }
        return AgendaEvent(
            id: id, calendarId: cal, title: title, start: start, end: start.addingTimeInterval(Double(minutes) * 60),
            isAllDay: false, timeZone: calendar.timeZone.identifier, location: location,
            calendarColor: source?.color, calendarName: source?.name,
            url: URL(string: "https://calendar.google.com/calendar/event?eid=\(id)")
        )
    }

    private func makeEvents() -> [AgendaEvent] {
        let today = AgendaDay.today(calendar: calendar, now: now())
        let floating = { (d: AgendaDay) in AgendaEvent.floatingDate(year: d.year, month: d.month, day: d.day) }
        // The "current" event always contains now, so the highlight is visible at any time of day.
        let currentStart = calendar.date(bySetting: .second, value: 0, of: now().addingTimeInterval(-20 * 60))!
        var result = [
            AgendaEvent(
                id: "allday", calendarId: "holidays", title: "Company offsite week", start: floating(today.previous()),
                end: floating(today.adding(days: 3)), isAllDay: true, timeZone: nil, location: nil,
                calendarColor: "#D9A77B", calendarName: "Holidays", url: URL(string: "https://calendar.google.com/")
            ),
            event("standup", "Daily standup", at(0, 9), minutes: 30, calendar: "work", location: "Google Meet"),
            event("now", "Product review", currentStart, minutes: 60, calendar: "work", location: "Room Atlas"),
            event("overlap", "Design sync", currentStart.addingTimeInterval(30 * 60), minutes: 45, calendar: "work"),
            event("checkin", "Team check-in", at(0, 14, 30), minutes: 30, calendar: "work"),
            event("gym", "Gym", at(0, 18), minutes: 60, calendar: "personal"),
        ]
        for offset in [-1, 1, 2] {
            result.append(event("standup\(offset)", "Daily standup", at(offset, 9), minutes: 30, calendar: "work"))
        }
        result.append(event("dentist", "Dentist", at(1, 15), minutes: 45, calendar: "personal", location: "Sveavägen 12"))
        return result
    }

    private func makeTasks() -> [AgendaTask] {
        let today = AgendaDay.today(calendar: calendar, now: now())
        func due(_ offset: Int) -> DateComponents { today.adding(days: offset).dateComponents }
        func task(
            _ id: String, _ title: String, list: String = "inbox", due: DateComponents?,
            done: Bool = false, notes: String? = nil
        ) -> AgendaTask {
            AgendaTask(
                id: id, listId: list, title: title, notes: notes, due: due,
                status: done ? .completed : .needsAction, completedAt: done ? now().addingTimeInterval(-3600) : nil,
                position: id, parentId: nil, url: URL(string: "https://tasks.google.com/task/\(id)")
            )
        }
        return [
            task("t1", "Review proposal", list: "work", due: due(0)),
            task("t2", "Send customer follow-up", list: "work", due: due(0)),
            task("t3", "Prepare presentation", due: due(0), notes: "Slides for Thursday"),
            task("t4", "Book flights", due: due(0), done: true),
            task("t5", "Update roadmap", list: "work", due: due(0), done: true),
            task("o1", "Submit expense report", due: due(-2)),
            task("o2", "Renew passport", due: due(-9), done: true),
            task("f1", "Plan sprint", list: "work", due: due(1)),
            task("u1", "Read architecture RFC", due: nil),
            task("u2", "Call the bank", due: nil),
        ]
    }
}
