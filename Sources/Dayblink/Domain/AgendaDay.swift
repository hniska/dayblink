import Foundation

/// A calendar day (year/month/day) in a given calendar and time zone.
/// `start` and `end` are computed with the calendar, so DST days are 23 h or 25 h long.
struct AgendaDay: Hashable, Sendable, Comparable, CustomStringConvertible {
    let year: Int
    let month: Int
    let day: Int
    let calendar: Calendar

    init(year: Int, month: Int, day: Int, calendar: Calendar = .current) {
        // Normalize (for example day 32) through the calendar.
        let comps = DateComponents(year: year, month: month, day: day, hour: 12)
        let date = calendar.date(from: comps) ?? Date()
        let n = calendar.dateComponents([.year, .month, .day], from: date)
        self.year = n.year!
        self.month = n.month!
        self.day = n.day!
        self.calendar = calendar
    }

    init(containing date: Date, calendar: Calendar = .current) {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        self.init(year: c.year!, month: c.month!, day: c.day!, calendar: calendar)
    }

    static func today(calendar: Calendar = .current, now: Date = Date()) -> AgendaDay {
        AgendaDay(containing: now, calendar: calendar)
    }

    var start: Date {
        calendar.startOfDay(for: calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12))!)
    }

    var end: Date { next().start }

    func adding(days: Int) -> AgendaDay {
        AgendaDay(year: year, month: month, day: day + days, calendar: calendar)
    }

    func next() -> AgendaDay { adding(days: 1) }
    func previous() -> AgendaDay { adding(days: -1) }

    func contains(_ date: Date) -> Bool { date >= start && date < end }

    var dateComponents: DateComponents { DateComponents(year: year, month: month, day: day) }

    /// Compares only the date, not the calendar.
    var ordinal: Int { year * 10_000 + month * 100 + day }

    static func < (lhs: AgendaDay, rhs: AgendaDay) -> Bool { lhs.ordinal < rhs.ordinal }

    static func == (lhs: AgendaDay, rhs: AgendaDay) -> Bool { lhs.ordinal == rhs.ordinal }

    func hash(into hasher: inout Hasher) { hasher.combine(ordinal) }

    var description: String { String(format: "%04d-%02d-%02d", year, month, day) }
}
