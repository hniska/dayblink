import Foundation

struct CalendarSource: Identifiable, Hashable, Sendable {
    let id: String
    var name: String
    var color: String?
    var isPrimary: Bool
    var isSelected: Bool
}

struct TaskListSource: Identifiable, Hashable, Sendable {
    let id: String
    var name: String
    var isSelected: Bool
}

enum SyncStatus: Equatable, Sendable {
    case idle(lastSuccess: Date?)
    case syncing(lastSuccess: Date?)
    case offline(lastSuccess: Date?)
    case failed(message: String, lastSuccess: Date?)

    var lastSuccess: Date? {
        switch self {
        case let .idle(d), let .syncing(d), let .offline(d), let .failed(_, d): d
        }
    }

    var isOffline: Bool {
        if case .offline = self { return true }
        return false
    }
}

enum SignedOutReason: Equatable, Sendable {
    case never
    case expired
    case missingScopes
}

enum AccountStatus: Equatable, Sendable {
    case signedOut(SignedOutReason)
    case signingIn
    case signedIn(email: String)
}

struct RepositoryError: LocalizedError, Equatable {
    let message: String
    var errorDescription: String? { message }
}

/// The only data source of the agenda UI. Implementations are `@Observable`.
@MainActor
protocol AgendaRepository: AnyObject {
    /// False until the first data (cache or network) is available.
    var hasLoaded: Bool { get }
    var events: [AgendaEvent] { get }
    var tasks: [AgendaTask] { get }
    var calendars: [CalendarSource] { get }
    var taskLists: [TaskListSource] { get }
    var syncStatus: SyncStatus { get }
    var account: AccountStatus { get }

    func start()
    /// The panel opened. Refreshes when the data is stale.
    func panelDidOpen()
    /// Makes sure that data for the day is available. Does not wait for the network.
    func ensureLoaded(for day: AgendaDay)
    func refresh() async
    func setCompleted(_ completed: Bool, taskID: String) async throws
    func addTask(title: String, listID: String, due: DateComponents?) async throws
    func setCalendar(_ id: String, selected: Bool)
    func setTaskList(_ id: String, selected: Bool)
    func signIn() async throws
    func signOut() async
}
