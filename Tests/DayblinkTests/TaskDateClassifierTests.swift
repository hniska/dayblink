import Foundation
import Testing
@testable import Dayblink

struct TaskDateClassifierTests {
    @Test(arguments: ["Europe/Stockholm", "America/Los_Angeles", "Pacific/Auckland", "UTC"])
    func allBuckets(tz: String) {
        let day = AgendaDay(year: 2026, month: 10, day: 20, calendar: calendar(tz))
        #expect(TaskDateClassifier.bucket(makeTask("a", due: "2026-10-20T00:00:00.000Z"), for: day) == .today)
        #expect(TaskDateClassifier.bucket(makeTask("b", due: "2026-10-19T00:00:00.000Z"), for: day) == .overdue)
        #expect(TaskDateClassifier.bucket(makeTask("c", due: "2026-10-21T00:00:00.000Z"), for: day) == .later)
        #expect(TaskDateClassifier.bucket(makeTask("d"), for: day) == .undated)
        #expect(TaskDateClassifier.bucket(makeTask("e", due: "2026-10-20T00:00:00.000Z", status: .completed), for: day) == .completed)
    }

    /// UTC midnight is still the previous evening in Los Angeles. The task must still be "today".
    @Test func utcMidnightDueIsSameDateInLosAngeles() {
        let la = calendar("America/Los_Angeles")
        let now = date("2026-10-20T08:00:00Z") // 01:00 in Los Angeles, Oct 20
        let today = AgendaDay.today(calendar: la, now: now)
        #expect(today.description == "2026-10-20")
        #expect(TaskDateClassifier.bucket(makeTask("a", due: "2026-10-20T00:00:00.000Z"), for: today) == .today)
    }

    /// In Auckland (UTC+13) UTC midnight of the 20th is already 13:00 on the 20th; at 00:30 on the 21st it is overdue.
    @Test func utcMidnightDueInAuckland() {
        let akl = calendar("Pacific/Auckland")
        let today = AgendaDay.today(calendar: akl, now: date("2026-10-20T11:30:00Z")) // 00:30 Oct 21 NZDT
        #expect(today.description == "2026-10-21")
        #expect(TaskDateClassifier.bucket(makeTask("a", due: "2026-10-20T00:00:00.000Z"), for: today) == .overdue)
        #expect(TaskDateClassifier.bucket(makeTask("b", due: "2026-10-21T00:00:00.000Z"), for: today) == .today)
    }

    @Test func parseAndFormatDue() {
        let c = TaskDue.parse("2026-03-09T00:00:00.000Z")
        #expect(c == DateComponents(year: 2026, month: 3, day: 9))
        #expect(TaskDue.format(c!) == "2026-03-09T00:00:00.000Z")
        #expect(TaskDue.parse("garbage") == nil)
    }
}
