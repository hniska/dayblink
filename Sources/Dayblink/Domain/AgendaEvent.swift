import Foundation

struct AgendaEvent: Identifiable, Hashable, Sendable {
    struct Key: Hashable, Sendable {
        let calendarId: String
        let eventId: String
    }

    let id: String
    let calendarId: String
    var title: String
    /// Timed events: real instants. All-day events: see `allDayStart` / `allDayEnd`.
    var start: Date
    var end: Date
    var isAllDay: Bool
    var timeZone: String?
    var location: String?
    /// Hex color, for example `#9fc6e7`.
    var calendarColor: String?
    var calendarName: String?
    var url: URL?

    var key: Key { Key(calendarId: calendarId, eventId: id) }

    /// All-day events store their dates as UTC midnight (floating dates). The end date is exclusive.
    static let floatingCalendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        return c
    }()

    static func floatingDate(year: Int, month: Int, day: Int) -> Date {
        floatingCalendar.date(from: DateComponents(year: year, month: month, day: day))!
    }

    /// First day of an all-day event (inclusive), in the given calendar.
    func allDayStart(in calendar: Calendar) -> AgendaDay {
        let c = Self.floatingCalendar.dateComponents([.year, .month, .day], from: start)
        return AgendaDay(year: c.year!, month: c.month!, day: c.day!, calendar: calendar)
    }

    /// Day after the last day of an all-day event (exclusive), in the given calendar.
    func allDayEnd(in calendar: Calendar) -> AgendaDay {
        let c = Self.floatingCalendar.dateComponents([.year, .month, .day], from: end)
        return AgendaDay(year: c.year!, month: c.month!, day: c.day!, calendar: calendar)
    }
}
