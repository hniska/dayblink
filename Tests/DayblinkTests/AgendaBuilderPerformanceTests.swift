import XCTest
@testable import Dayblink

final class AgendaBuilderPerformanceTests: XCTestCase {
    func testSnapshotWith2000TasksAnd500Events() {
        let cal = calendar("Europe/Stockholm")
        let now = date("2026-10-20T08:00:00Z")
        let today = AgendaDay(containing: now, calendar: cal)
        let events = (0..<500).map { i -> AgendaEvent in
            let start = today.adding(days: i % 11 - 3).start.addingTimeInterval(Double(i % 20) * 1800)
            return AgendaEvent(
                id: "e\(i)", calendarId: "C\(i % 5)", title: "Event \(i)", start: start, end: start.addingTimeInterval(1800),
                isAllDay: false, timeZone: nil, location: nil, calendarColor: nil, url: nil
            )
        }
        let tasks = (0..<2000).map { i -> AgendaTask in
            let due: DateComponents? = i % 4 == 0 ? nil : today.adding(days: i % 30 - 15).dateComponents
            return AgendaTask(
                id: "t\(i)", listId: "L\(i % 3)", title: "Task \(i)", notes: nil, due: due,
                status: i % 7 == 0 ? .completed : .needsAction, completedAt: nil,
                position: String(format: "%020d", i), parentId: nil, url: nil
            )
        }
        measure {
            let snapshot = AgendaBuilder.snapshot(events: events, tasks: tasks, day: today, now: now, settings: AgendaSettings())
            XCTAssertFalse(snapshot.tasks.isEmpty)
        }
    }
}
