import Foundation
import Testing
@testable import Dayblink

struct LocalStoreTests {
    let sthlm = calendar("Europe/Stockholm")
    let now = date("2026-10-20T08:00:00Z")
    var window: DateInterval { CalendarService.window(around: AgendaDay(year: 2026, month: 10, day: 20, calendar: sthlm)) }

    @Test func windowReplaceRemovesDeletedEvents() async throws {
        let store = try LocalStore.make(inMemory: true)
        let a = makeEvent("a", "2026-10-20T07:00:00Z", "2026-10-20T08:00:00Z")
        let b = makeEvent("b", "2026-10-21T07:00:00Z", "2026-10-21T08:00:00Z")
        try await store.replaceEvents(calendarID: "C1", window: window, events: [a, b], now: now)
        #expect(try await store.load().events.map(\.id).sorted() == ["a", "b"])
        try await store.replaceEvents(calendarID: "C1", window: window, events: [a], now: now)
        #expect(try await store.load().events.map(\.id) == ["a"])
    }

    @Test func windowReplaceKeepsEventsOutsideWindowAndOtherCalendars() async throws {
        let store = try LocalStore.make(inMemory: true)
        let far = makeEvent("far", "2026-12-01T07:00:00Z", "2026-12-01T08:00:00Z")
        let other = makeEvent("o", "2026-10-20T07:00:00Z", "2026-10-20T08:00:00Z", calendar: "C2")
        try await store.replaceEvents(calendarID: "C1", window: DateInterval(start: date("2026-11-28T00:00:00Z"), end: date("2026-12-05T00:00:00Z")), events: [far], now: now)
        try await store.replaceEvents(calendarID: "C2", window: window, events: [other], now: now)
        try await store.replaceEvents(calendarID: "C1", window: window, events: [], now: now)
        #expect(try await store.load().events.map(\.id).sorted() == ["far", "o"])
    }

    @Test func coverageGrowsWhenWindowsTouch() async throws {
        let store = try LocalStore.make(inMemory: true)
        let day = AgendaDay(year: 2026, month: 10, day: 20, calendar: sthlm)
        let w1 = CalendarService.window(around: day)
        let w2 = CalendarService.window(around: day.adding(days: 8))
        try await store.replaceEvents(calendarID: "C1", window: w1, events: [], now: now)
        try await store.replaceEvents(calendarID: "C1", window: w2, events: [], now: now)
        #expect(try await store.coverage(calendarID: "C1") == DateInterval(start: w1.start, end: w2.end))
        let far = CalendarService.window(around: day.adding(days: 60))
        try await store.replaceEvents(calendarID: "C1", window: far, events: [], now: now)
        #expect(try await store.coverage(calendarID: "C1") == far)
    }

    @Test func taskUpsertMakesNoDuplicatesAfterTwoRefreshes() async throws {
        let store = try LocalStore.make(inMemory: true)
        let tasks = [makeTask("t1", list: "L1"), makeTask("t2", list: "L1")]
        try await store.replaceTasks(listID: "L1", tasks: tasks, now: now)
        var changed = tasks
        changed[0].title = "renamed"
        try await store.replaceTasks(listID: "L1", tasks: changed, now: now)
        let loaded = try await store.load().tasks
        #expect(loaded.count == 2)
        #expect(loaded.first { $0.id == "t1" }?.title == "renamed")
        try await store.replaceTasks(listID: "L1", tasks: [changed[1]], now: now)
        #expect(try await store.load().tasks.map(\.id) == ["t2"])
    }

    @Test func refreshDuringPendingCompletionKeepsTaskCompleted() async throws {
        let store = try LocalStore.make(inMemory: true)
        let task = makeTask("t1", due: "2026-10-20T00:00:00.000Z", list: "L1")
        try await store.replaceTasks(listID: "L1", tasks: [task], now: now)
        let change = try await store.beginChange(.complete, task: task, now: now)
        // A refresh that started before the change finished still has the task open.
        try await store.replaceTasks(listID: "L1", tasks: [task], now: now)
        #expect(try await store.load().tasks.first?.status == .completed)
        // Also a refresh result without the task does not delete it.
        try await store.replaceTasks(listID: "L1", tasks: [], now: now)
        #expect(try await store.load().tasks.count == 1)
        var server = task
        server.status = .completed
        try await store.finishChange(change, serverTask: server)
        #expect(try await store.pendingTaskIDs().isEmpty)
        #expect(try await store.load().tasks.first?.status == .completed)
    }

    @Test func rollbackRestoresOriginal() async throws {
        let store = try LocalStore.make(inMemory: true)
        let task = makeTask("t1", list: "L1")
        try await store.replaceTasks(listID: "L1", tasks: [task], now: now)
        let change = try await store.beginChange(.complete, task: task, now: now)
        #expect(try await store.load().tasks.first?.status == .completed)
        try await store.rollbackChange(change)
        #expect(try await store.load().tasks.first?.status == .needsAction)
        #expect(try await store.pendingTaskIDs().isEmpty)
    }

    @Test func sourceSelectionDefaultsAndPersists() async throws {
        let store = try LocalStore.make(inMemory: true)
        let cals = [
            CalendarSource(id: "p", name: "P", color: nil, isPrimary: true, isSelected: true),
            CalendarSource(id: "x", name: "X", color: nil, isPrimary: false, isSelected: false),
        ]
        try await store.updateSources(calendars: cals, taskLists: [TaskListSource(id: "L1", name: "L", isSelected: true)])
        var data = try await store.load()
        #expect(data.calendars.map(\.isSelected) == [true, false])
        #expect(data.taskLists.map(\.isSelected) == [true])
        try await store.setSelected(.calendar, id: "x", selected: true)
        try await store.setSelected(.calendar, id: "p", selected: false)
        try await store.updateSources(calendars: cals, taskLists: nil)
        data = try await store.load()
        #expect(data.calendars.map(\.isSelected) == [false, true])
    }

    @Test func removedSourceDeletesItsData() async throws {
        let store = try LocalStore.make(inMemory: true)
        try await store.updateSources(calendars: nil, taskLists: [TaskListSource(id: "L1", name: "A", isSelected: true), TaskListSource(id: "L2", name: "B", isSelected: true)])
        try await store.replaceTasks(listID: "L2", tasks: [makeTask("t", list: "L2")], now: now)
        try await store.updateSources(calendars: nil, taskLists: [TaskListSource(id: "L1", name: "A", isSelected: true)])
        #expect(try await store.load().tasks.isEmpty)
    }

    @Test func deleteAllClearsEverything() async throws {
        let store = try LocalStore.make(inMemory: true)
        try await store.replaceTasks(listID: "L1", tasks: [makeTask("t1", list: "L1")], now: now)
        try await store.deleteAll()
        #expect(try await store.load() == CachedData())
    }
}
