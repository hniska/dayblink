import Foundation

/// The days of one month for the month calendar, in rows of one week.
///
/// Week numbers and rows always follow ISO 8601 (the Swedish way): a week starts on Monday,
/// and week 1 is the week that contains 4 January. This does not change with the system locale.
struct MonthGrid: Equatable {
    struct Week: Equatable, Identifiable {
        /// ISO 8601 week number.
        let number: Int
        /// Monday to Sunday.
        let days: [AgendaDay]
        var id: Int { days[0].ordinal }
    }

    static let rowCount = 6

    let year: Int
    let month: Int
    /// Always `rowCount` rows, so the height of the calendar does not change between months.
    let weeks: [Week]
    /// Short weekday names in the locale of the calendar, Monday first.
    let weekdaySymbols: [String]
    private let calendar: Calendar

    init(containing day: AgendaDay) {
        let calendar = day.calendar
        let first = AgendaDay(year: day.year, month: day.month, day: 1, calendar: calendar)
        var iso = Calendar(identifier: .iso8601)
        iso.timeZone = calendar.timeZone

        // `.weekday` is 1 = Sunday … 7 = Saturday in all Gregorian calendars.
        let weekday = iso.component(.weekday, from: first.start)
        let monday = first.adding(days: -((weekday + 5) % 7))

        self.year = first.year
        self.month = first.month
        self.calendar = calendar
        self.weeks = (0..<Self.rowCount).map { row in
            let start = monday.adding(days: 7 * row)
            return Week(
                number: iso.component(.weekOfYear, from: start.start),
                days: (0..<7).map { start.adding(days: $0) }
            )
        }
        let symbols = calendar.shortStandaloneWeekdaySymbols
        self.weekdaySymbols = Array(symbols[1...] + symbols[..<1])
    }

    func isInMonth(_ day: AgendaDay) -> Bool {
        day.year == year && day.month == month
    }

    /// The first day of the month.
    var firstDay: AgendaDay { AgendaDay(year: year, month: month, day: 1, calendar: calendar) }

    func adding(months: Int) -> MonthGrid {
        MonthGrid(containing: AgendaDay(year: year, month: month + months, day: 1, calendar: calendar))
    }

    func next() -> MonthGrid { adding(months: 1) }
    func previous() -> MonthGrid { adding(months: -1) }
}
