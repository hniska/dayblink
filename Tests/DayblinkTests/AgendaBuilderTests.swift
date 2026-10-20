import Foundation
import Testing
@testable import Dayblink

struct AgendaBuilderTests {
    let sthlm = calendar("Europe/Stockholm")
    let now = date("2026-10-20T09:30:00Z") // 11:30 Stockholm
    var today: AgendaDay { AgendaDay(containing: now, calendar: sthlm) }

    let tasks: [AgendaTask] = [
        makeTask("open1", due: "2026-10-20T00:00:00.000Z"),
        makeTask("open2", due: "2026-10-20T00:00:00.000Z"),
        makeTask("done1", due: "2026-10-20T00:00:00.000Z", status: .completed),
        makeTask("late", due: "2026-10-15T00:00:00.000Z"),
        makeTask("lateDoneToday", due: "2026-10-15T00:00:00.000Z", status: .completed, completedAt: date("2026-10-20T08:00:00Z")),
        makeTask("inboxDoneToday", status: .completed, completedAt: date("2026-10-20T08:00:00Z")),
        makeTask("future", due: "2026-10-22T00:00:00.000Z"),
        makeTask("undated"),
    ]

    func build(day: AgendaDay? = nil, events: [AgendaEvent] = [], settings: AgendaSettings = .init()) -> AgendaSnapshot {
        AgendaBuilder.snapshot(events: events, tasks: tasks, day: day ?? today, now: now, settings: settings)
    }

    @Test func sectionsForToday() {
        let s = build()
        #expect(s.isToday)
        #expect(s.tasks.map(\.id) == ["open1", "open2", "done1"])
        #expect(s.overdue.map(\.id) == ["late"])
        #expect(s.inbox.map(\.id) == ["undated"])
    }

    @Test func progressIgnoresOverdueAndUndatedCompletedToday() {
        #expect(build().progress == TaskProgress(done: 1, total: 3))
    }

    @Test func overdueOnlyOnToday() {
        let tomorrow = build(day: today.next())
        #expect(!tomorrow.isToday)
        #expect(tomorrow.overdue.isEmpty)
        #expect(tomorrow.tasks.isEmpty)
        let future = build(day: today.adding(days: 2))
        #expect(future.tasks.map(\.id) == ["future"])
        #expect(future.progress == TaskProgress(done: 0, total: 1))
    }

    @Test func pastDayShowsItsOwnTasksAndProgress() {
        let s = build(day: AgendaDay(year: 2026, month: 10, day: 15, calendar: sthlm))
        #expect(s.tasks.map(\.id) == ["late", "lateDoneToday"])
        #expect(s.progress == TaskProgress(done: 1, total: 2))
        #expect(s.overdue.isEmpty)
    }

    @Test func inboxHiddenWhenSettingOff() {
        #expect(build(settings: AgendaSettings(showUndatedTasks: false)).inbox.isEmpty)
    }

    @Test func currentAndNextEvent() {
        let events = [
            makeEvent("standup", "2026-10-20T07:00:00Z", "2026-10-20T07:30:00Z"),
            makeEvent("review", "2026-10-20T09:00:00Z", "2026-10-20T10:00:00Z"),
            makeEvent("checkin", "2026-10-20T12:30:00Z", "2026-10-20T13:00:00Z"),
            makeAllDay("allday", "2026-10-20", "2026-10-21"),
        ]
        let s = build(events: events)
        #expect(s.schedule.map(\.id) == ["allday", "standup", "review", "checkin"])
        #expect(s.currentEventID?.eventId == "review")
        #expect(s.nextEventID?.eventId == "checkin")
        #expect(build(day: today.next(), events: events).currentEventID == nil)
    }

    @Test func itemIDsFollowDisplayOrder() {
        let events = [makeEvent("review", "2026-10-20T09:00:00Z", "2026-10-20T10:00:00Z")]
        let s = build(events: events)
        #expect(s.itemIDs(includeInbox: false).count == 1 + 3 + 1)
        #expect(s.itemIDs(includeInbox: true).last == .task("undated"))
    }
}
