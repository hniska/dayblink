import Foundation

enum AgendaItemID: Hashable, Sendable {
    case event(AgendaEvent.Key)
    case task(String)
}

struct AgendaSettings: Sendable, Equatable {
    var showUndatedTasks = true
}

struct TaskProgress: Sendable, Equatable {
    var done: Int
    var total: Int
}

struct AgendaSnapshot: Sendable, Equatable {
    var day: AgendaDay
    var isToday: Bool
    var schedule: [AgendaEvent]
    /// Tasks due on the day: open first, then completed.
    var tasks: [AgendaTask]
    /// Open tasks due before the day. Only filled when the day is today.
    var overdue: [AgendaTask]
    /// Open tasks without a due date. Empty when the setting is off.
    var inbox: [AgendaTask]
    var currentEventID: AgendaEvent.Key?
    var nextEventID: AgendaEvent.Key?
    var progress: TaskProgress

    /// Items in display order, for keyboard selection.
    func itemIDs(includeInbox: Bool) -> [AgendaItemID] {
        schedule.map { .event($0.key) }
            + tasks.map { .task($0.id) }
            + overdue.map { .task($0.id) }
            + (includeInbox ? inbox.map { .task($0.id) } : [])
    }

    func task(id: String) -> AgendaTask? {
        tasks.first { $0.id == id } ?? overdue.first { $0.id == id } ?? inbox.first { $0.id == id }
    }

    func event(key: AgendaEvent.Key) -> AgendaEvent? {
        schedule.first { $0.key == key }
    }
}
