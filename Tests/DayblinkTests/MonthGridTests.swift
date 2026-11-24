import Foundation
import Testing
@testable import Dayblink

struct MonthGridTests {
    let sthlm = calendar("Europe/Stockholm")

    /// A US calendar: weeks start on Sunday and week 1 is the week with 1 January.
    var us: Calendar {
        var c = calendar("America/New_York")
        c.locale = Locale(identifier: "en_US")
        c.firstWeekday = 1
        c.minimumDaysInFirstWeek = 1
        return c
    }

    private func grid(_ year: Int, _ month: Int, _ day: Int = 15, _ cal: Calendar? = nil) -> MonthGrid {
        MonthGrid(containing: AgendaDay(year: year, month: month, day: day, calendar: cal ?? sthlm))
    }

    @Test func july2011MatchesFantasticalScreenshot() {
        let g = grid(2011, 7)
        #expect(g.year == 2011 && g.month == 7)
        #expect(g.weeks.count == 6)
        #expect(g.weeks.map(\.number) == [26, 27, 28, 29, 30, 31])
        #expect(g.weeks.first?.days.first?.description == "2011-06-27")
        #expect(g.weeks.last?.days.last?.description == "2011-08-07")
        #expect(g.weeks.allSatisfy { $0.days.count == 7 })
    }

    @Test func rowsAreConsecutiveDays() {
        let days = grid(2026, 3).weeks.flatMap(\.days)
        #expect(days.count == 42)
        for (a, b) in zip(days, days.dropFirst()) {
            #expect(a.next() == b)
        }
    }

    @Test func alwaysMondayFirstAndISOWeeksEvenForUSCalendar() {
        let g = grid(2026, 2, 10, us)
        #expect(g.weeks.first?.days.first?.description == "2026-01-26")
        #expect(g.weeks.first?.number == 5)
        // Every row starts on a Monday.
        for week in g.weeks {
            #expect(Calendar(identifier: .gregorian).component(.weekday, from: week.days[0].start.addingTimeInterval(12 * 3600)) == 2)
        }
        #expect(g.weekdaySymbols.count == 7)
        #expect(g.weekdaySymbols.first == us.shortStandaloneWeekdaySymbols[1])
        #expect(g.weekdaySymbols.last == us.shortStandaloneWeekdaySymbols[0])
    }

    @Test func swedishWeekNumbersAtYearEnd() {
        // 2020 has 53 ISO weeks: Mon 28 Dec 2020 is week 53.
        let jan2021 = grid(2021, 1)
        #expect(jan2021.weeks.first?.days.first?.description == "2020-12-28")
        #expect(jan2021.weeks.first?.number == 53)
        #expect(jan2021.weeks[1].number == 1)

        // Mon 30 Dec 2024 is in week 1 of 2025.
        let dec2024 = grid(2024, 12)
        let last = dec2024.weeks.first { $0.days.first?.description == "2024-12-30" }
        #expect(last?.number == 1)

        // 2026 has 53 ISO weeks.
        #expect(grid(2027, 1).weeks.first?.number == 53)
        // The US calendar would say week 1 here; the grid still uses ISO.
        #expect(grid(2027, 1, 15, us).weeks.first?.number == 53)
    }

    @Test func monthWhereFirstIsMondayStartsOnTheFirst() {
        let g = grid(2026, 6)  // 1 June 2026 is a Monday.
        #expect(g.weeks.first?.days.first?.description == "2026-06-01")
        #expect(g.weeks.count == 6)
    }

    @Test func isInMonth() {
        let g = grid(2011, 7)
        #expect(!g.isInMonth(AgendaDay(year: 2011, month: 6, day: 30, calendar: sthlm)))
        #expect(g.isInMonth(AgendaDay(year: 2011, month: 7, day: 1, calendar: sthlm)))
        #expect(g.isInMonth(AgendaDay(year: 2011, month: 7, day: 31, calendar: sthlm)))
        #expect(!g.isInMonth(AgendaDay(year: 2011, month: 8, day: 1, calendar: sthlm)))
    }

    @Test func nextAndPreviousCrossYear() {
        let dec = grid(2026, 12, 31)
        #expect(dec.next().year == 2027 && dec.next().month == 1)
        #expect(dec.next().previous() == grid(2026, 12, 1))
        // 31 March → previous month is February, not 3 March.
        let mar = grid(2026, 3, 31)
        #expect(mar.previous().month == 2)
    }
}
