import Foundation
@testable import Dayblink

func calendar(_ tz: String) -> Calendar {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = TimeZone(identifier: tz)!
    return c
}

func date(_ s: String) -> Date {
    try! Date(s, strategy: .iso8601)
}

func makeTask(
    _ id: String,
    due: String? = nil,
    status: AgendaTask.Status = .needsAction,
    completedAt: Date? = nil,
    list: String = "L1",
    position: String? = nil
) -> AgendaTask {
    AgendaTask(
        id: id, listId: list, title: id, notes: nil,
        due: due.flatMap(TaskDue.parse), status: status, completedAt: completedAt,
        position: position ?? id, parentId: nil, url: nil
    )
}

func makeEvent(_ id: String, _ start: String, _ end: String, calendar: String = "C1", title: String? = nil) -> AgendaEvent {
    AgendaEvent(
        id: id, calendarId: calendar, title: title ?? id, start: date(start), end: date(end),
        isAllDay: false, timeZone: nil, location: nil, calendarColor: nil, url: nil
    )
}

/// All-day event from `first` to `endExclusive` (YYYY-MM-DD).
func makeAllDay(_ id: String, _ first: String, _ endExclusive: String, calendar: String = "C1") -> AgendaEvent {
    func floating(_ s: String) -> Date {
        let c = TaskDue.parse(s)!
        return AgendaEvent.floatingDate(year: c.year!, month: c.month!, day: c.day!)
    }
    return AgendaEvent(
        id: id, calendarId: calendar, title: id, start: floating(first), end: floating(endExclusive),
        isAllDay: true, timeZone: nil, location: nil, calendarColor: nil, url: nil
    )
}
