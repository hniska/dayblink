import Foundation
import Testing
@testable import Dayblink

struct EventDayFilterTests {
    let sthlm = calendar("Europe/Stockholm")
    var oct20: AgendaDay { AgendaDay(year: 2026, month: 10, day: 20, calendar: sthlm) }

    @Test func multiDayTimedEventShowsOnEveryDay() {
        let e = makeEvent("trip", "2026-10-19T08:00:00Z", "2026-10-21T10:00:00Z")
        #expect(EventDayFilter.isOnDay(e, oct20.previous()))
        #expect(EventDayFilter.isOnDay(e, oct20))
        #expect(EventDayFilter.isOnDay(e, oct20.next()))
        #expect(!EventDayFilter.isOnDay(e, oct20.adding(days: 2)))
    }

    @Test func allDayEndIsExclusive() {
        let e = makeAllDay("holiday", "2026-10-20", "2026-10-21")
        #expect(EventDayFilter.isOnDay(e, oct20))
        #expect(!EventDayFilter.isOnDay(e, oct20.next()))
        #expect(!EventDayFilter.isOnDay(e, oct20.previous()))
    }

    @Test func allDayDateIsTheSameInEveryTimeZone() {
        let e = makeAllDay("holiday", "2026-10-20", "2026-10-21")
        for tz in ["America/Los_Angeles", "Pacific/Auckland"] {
            let day = AgendaDay(year: 2026, month: 10, day: 20, calendar: calendar(tz))
            #expect(EventDayFilter.isOnDay(e, day))
            #expect(!EventDayFilter.isOnDay(e, day.next()))
        }
    }

    @Test func eventCrossingMidnightShowsOnBothDays() {
        // 23:00–01:00 Stockholm time (UTC+2).
        let e = makeEvent("late", "2026-10-20T21:00:00Z", "2026-10-20T23:00:00Z")
        #expect(EventDayFilter.isOnDay(e, oct20))
        #expect(EventDayFilter.isOnDay(e, oct20.next()))
    }

    @Test func eventEndingAtMidnightIsNotOnNextDay() {
        let e = makeEvent("evening", "2026-10-20T20:00:00Z", "2026-10-20T22:00:00Z") // ends 00:00 local
        #expect(EventDayFilter.isOnDay(e, oct20))
        #expect(!EventDayFilter.isOnDay(e, oct20.next()))
    }

    @Test func sortAllDayFirstThenStartThenTitle() {
        let events = [
            makeEvent("b", "2026-10-20T09:00:00Z", "2026-10-20T10:00:00Z", title: "Beta"),
            makeEvent("a", "2026-10-20T09:00:00Z", "2026-10-20T10:00:00Z", title: "Alpha"),
            makeEvent("early", "2026-10-20T07:00:00Z", "2026-10-20T08:00:00Z"),
            makeAllDay("allday", "2026-10-20", "2026-10-21"),
        ]
        #expect(EventDayFilter.events(events, on: oct20).map(\.id) == ["allday", "early", "a", "b"])
    }

    @Test func duplicatesRemovedByCalendarAndEventID() {
        let e = makeEvent("x", "2026-10-20T09:00:00Z", "2026-10-20T10:00:00Z")
        let sameIdOtherCalendar = makeEvent("x", "2026-10-20T09:00:00Z", "2026-10-20T10:00:00Z", calendar: "C2")
        let result = EventDayFilter.events([e, e, sameIdOtherCalendar], on: oct20)
        #expect(result.count == 2)
    }
}
