import Foundation

struct AgendaTask: Identifiable, Hashable, Sendable, Codable {
    enum Status: String, Sendable, Codable {
        case needsAction
        case completed
    }

    let id: String
    var listId: String
    var title: String
    var notes: String?
    /// Date only (year, month, day). Google Tasks has no time for `due`.
    var due: DateComponents?
    var status: Status
    var completedAt: Date?
    var position: String?
    var parentId: String?
    var url: URL?
    var updated: Date?

    var isCompleted: Bool { status == .completed }

    var dueOrdinal: Int? {
        guard let y = due?.year, let m = due?.month, let d = due?.day else { return nil }
        return y * 10_000 + m * 100 + d
    }
}

enum TaskDue {
    /// Parses Google Tasks `due` (RFC 3339, always `T00:00:00.000Z`). Only the date part is used.
    static func parse(_ string: String) -> DateComponents? {
        let datePart = string.prefix(10).split(separator: "-")
        guard datePart.count == 3,
              let y = Int(datePart[0]), let m = Int(datePart[1]), let d = Int(datePart[2]),
              (1...12).contains(m), (1...31).contains(d)
        else { return nil }
        return DateComponents(year: y, month: m, day: d)
    }

    /// Formats a date for the Google Tasks API: `YYYY-MM-DDT00:00:00.000Z`.
    static func format(_ c: DateComponents) -> String {
        String(format: "%04d-%02d-%02dT00:00:00.000Z", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }
}
