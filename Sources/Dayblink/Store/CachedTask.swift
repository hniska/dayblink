import Foundation
import SwiftData

@Model
final class CachedTask {
    @Attribute(.unique) var taskId: String
    var listId: String
    var title: String
    var notes: String?
    /// yyyymmdd, or nil for undated tasks.
    var dueOrdinal: Int?
    var status: String
    var completedAt: Date?
    var position: String?
    var parentId: String?
    var url: String?
    var updated: Date?

    init(_ t: AgendaTask) {
        taskId = t.id
        listId = t.listId
        title = t.title
        status = t.status.rawValue
        apply(t)
    }

    func apply(_ t: AgendaTask) {
        listId = t.listId
        title = t.title
        notes = t.notes
        dueOrdinal = t.dueOrdinal
        status = t.status.rawValue
        completedAt = t.completedAt
        position = t.position
        parentId = t.parentId
        url = t.url?.absoluteString
        updated = t.updated
    }

    var agendaTask: AgendaTask {
        AgendaTask(
            id: taskId, listId: listId, title: title, notes: notes,
            due: dueOrdinal.map { DateComponents(year: $0 / 10_000, month: $0 / 100 % 100, day: $0 % 100) },
            status: AgendaTask.Status(rawValue: status) ?? .needsAction,
            completedAt: completedAt, position: position, parentId: parentId,
            url: url.flatMap(URL.init(string:)), updated: updated
        )
    }
}

/// A local task change whose API call has not finished yet.
@Model
final class PendingTaskChange {
    enum Kind: String, Codable {
        case complete, uncomplete, insert
    }

    @Attribute(.unique) var changeId: UUID
    /// Server id, or a local temporary id for inserts.
    var taskId: String
    var kind: String
    /// The task before the change (nil for inserts), for rollback.
    var original: Data?
    var startedAt: Date

    init(taskId: String, kind: Kind, original: Data?, startedAt: Date) {
        changeId = UUID()
        self.taskId = taskId
        self.kind = kind.rawValue
        self.original = original
        self.startedAt = startedAt
    }
}
