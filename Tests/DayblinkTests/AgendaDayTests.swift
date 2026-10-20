import Foundation
import Testing
@testable import Dayblink

struct AgendaDayTests {
    let sthlm = calendar("Europe/Stockholm")

    @Test func springForwardDayIs23Hours() {
        let day = AgendaDay(year: 2026, month: 3, day: 29, calendar: sthlm)
        #expect(day.end.timeIntervalSince(day.start) == 23 * 3600)
        #expect(day.start == date("2026-03-28T23:00:00Z"))
        #expect(day.next() == AgendaDay(year: 2026, month: 3, day: 30, calendar: sthlm))
    }

    @Test func fallBackDayIs25Hours() {
        let day = AgendaDay(year: 2026, month: 10, day: 25, calendar: sthlm)
        #expect(day.end.timeIntervalSince(day.start) == 25 * 3600)
        #expect(day.end == date("2026-10-25T23:00:00Z"))
        #expect(day.previous().next() == day)
    }

    @Test func nextAndPreviousCrossMonthAndYear() {
        let day = AgendaDay(year: 2026, month: 12, day: 31, calendar: sthlm)
        #expect(day.next().description == "2027-01-01")
        #expect(AgendaDay(year: 2026, month: 3, day: 1, calendar: sthlm).previous().description == "2026-02-28")
    }

    @Test func containsUsesHalfOpenInterval() {
        let day = AgendaDay(year: 2026, month: 10, day: 20, calendar: sthlm)
        #expect(day.contains(day.start))
        #expect(!day.contains(day.end))
        #expect(AgendaDay(containing: date("2026-10-19T22:30:00Z"), calendar: sthlm) == day)
    }
}
