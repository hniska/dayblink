import Foundation

enum EventDayFilter {
    static func isOnDay(_ event: AgendaEvent, _ day: AgendaDay) -> Bool {
        if event.isAllDay {
            let first = event.allDayStart(in: day.calendar)
            let endExclusive = event.allDayEnd(in: day.calendar)
            // Zero-length all-day events count as one day.
            return first <= day && (day < endExclusive || (first == endExclusive && first == day))
        }
        if event.start == event.end { return day.contains(event.start) }
        return event.start < day.end && event.end > day.start
    }

    /// Events on the day: duplicates removed by (calendarId, eventId), all-day first, then start time, then title.
    static func events(_ events: [AgendaEvent], on day: AgendaDay) -> [AgendaEvent] {
        var seen = Set<AgendaEvent.Key>()
        return events
            .filter { isOnDay($0, day) && seen.insert($0.key).inserted }
            .sorted(by: order)
    }

    static func order(_ a: AgendaEvent, _ b: AgendaEvent) -> Bool {
        if a.isAllDay != b.isAllDay { return a.isAllDay }
        if a.start != b.start { return a.start < b.start }
        let byTitle = a.title.localizedStandardCompare(b.title)
        if byTitle != .orderedSame { return byTitle == .orderedAscending }
        return a.id < b.id
    }
}
