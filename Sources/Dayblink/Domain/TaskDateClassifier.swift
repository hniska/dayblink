import Foundation

enum TaskBucket: Sendable, Equatable {
    case today
    case overdue
    case later
    case undated
    case completed
}

enum TaskDateClassifier {
    /// Compares the task due date with the day as dates, never as instants.
    static func bucket(_ task: AgendaTask, for day: AgendaDay) -> TaskBucket {
        if task.isCompleted { return .completed }
        guard let due = task.dueOrdinal else { return .undated }
        if due == day.ordinal { return .today }
        return due < day.ordinal ? .overdue : .later
    }
}
