import Foundation
import Testing
@testable import Dayblink

struct GoogleServicesTests {
    let google = FakeGoogle()
    var client: GoogleAPIClient { GoogleAPIClient(auth: FakeAuth(tokens: ["t"]), transport: google) }
    let sthlm = calendar("Europe/Stockholm")
    var day: AgendaDay { AgendaDay(year: 2026, month: 10, day: 20, calendar: sthlm) }
    let primary = CalendarSource(id: "me@example.com", name: "Me", color: "#9fc6e7", isPrimary: true, isSelected: true)

    @Test func calendarListPaging() async throws {
        let calendars = try await CalendarService(client: client).calendars()
        #expect(calendars.map(\.id) == ["me@example.com", "team@group.calendar.google.com", "en.swedish#holiday@group.v.calendar.google.com"])
        #expect(calendars.map(\.name) == ["me@example.com", "Team (shared)", "Holidays in Sweden"])
        #expect(calendars.map(\.isSelected) == [true, false, false])
        #expect(google.requests(pathContaining: "calendarList").count == 2)
    }

    @Test func calendarIDIsPercentEncodedInPath() async throws {
        let holiday = CalendarSource(id: "en.swedish#holiday@group.v.calendar.google.com", name: "H", color: nil, isPrimary: false, isSelected: true)
        _ = try await CalendarService(client: client).events(calendar: holiday, window: CalendarService.window(around: day), timeZone: sthlm.timeZone)
        let url = try #require(google.requests.first?.url?.absoluteString)
        #expect(url.contains("/calendars/en.swedish%23holiday%40group.v.calendar.google.com/events"))
    }

    @Test func eventsPagingAndNormalization() async throws {
        let window = CalendarService.window(around: day)
        let events = try await CalendarService(client: client).events(calendar: primary, window: window, timeZone: sthlm.timeZone)
        #expect(events.map(\.id) == ["allday1", "standup_20261020T070000Z", "standup_20261021T070000Z", "review", "notitle"])
        #expect(!events.contains { $0.id == "cancelled1" })
        let allDay = try #require(events.first)
        #expect(allDay.isAllDay)
        #expect(allDay.allDayStart(in: sthlm).description == "2026-10-20")
        #expect(allDay.allDayEnd(in: sthlm).description == "2026-10-22")
        #expect(allDay.url?.absoluteString == "https://www.google.com/calendar/event?eid=allday1")
        #expect(allDay.calendarColor == "#9fc6e7")
        let standup = events[1]
        #expect(standup.start == date("2026-10-20T07:00:00Z"))
        #expect(standup.timeZone == "Europe/Stockholm")
        #expect(events.last?.title == "(No title)")
        // Recurring instances on the day: one each, no duplicates.
        let onDay = EventDayFilter.events(events, on: day)
        #expect(onDay.map(\.id) == ["allday1", "standup_20261020T070000Z", "review", "notitle"])
    }

    @Test func eventsRequestParameters() async throws {
        _ = try await CalendarService(client: client).events(calendar: primary, window: CalendarService.window(around: day), timeZone: sthlm.timeZone)
        let first = try #require(google.requests.first)
        let q = FakeGoogle.query(first)
        #expect(q["singleEvents"] == "true")
        #expect(q["orderBy"] == "startTime")
        #expect(q["showDeleted"] == "false")
        #expect(q["maxResults"] == "250")
        #expect(q["timeMin"] == "2026-10-17T00:00:00+02:00")
        #expect(q["timeMax"] == "2026-10-28T00:00:00+01:00") // day +7 inclusive; DST ends on Oct 25
        #expect(FakeGoogle.query(google.requests[1])["pageToken"] == "EV_PAGE_2")
    }

    /// Regression: Google reads a raw "+" in the query as a space, and rejects "…00:00:00 02:00" with HTTP 400.
    @Test func eventsTimeOffsetPlusIsPercentEncodedOnTheWire() async throws {
        _ = try await CalendarService(client: client).events(calendar: primary, window: CalendarService.window(around: day), timeZone: sthlm.timeZone)
        let raw = try #require(google.requests.first?.url?.query(percentEncoded: true))
        #expect(raw.contains("timeMin=2026-10-17T00:00:00%2B02:00"))
        #expect(raw.contains("timeMax=2026-10-28T00:00:00%2B01:00"))
        #expect(!raw.contains("+"))
    }

    @Test func plusInAnyQueryValueIsPercentEncoded() throws {
        let url = GoogleURL.make("https://example.com/x", query: ["q": "a+b c&d"])
        #expect(url.query(percentEncoded: true) == "q=a%2Bb%20c%26d")
    }

    @Test func tasksTwoQueriesAndMapping() async throws {
        let today = day
        let tasks = try await TasksService(client: client).tasks(listID: "LIST_A", completedMin: TasksService.completedMin(today: today))
        let ids = Set(tasks.map(\.id))
        #expect(ids == ["open-today", "open-undated", "open-ancient", "done-recent"])
        #expect(!ids.contains("done-old"))
        // The open-tasks request has no completedMin.
        let openRequests = google.requests.filter { FakeGoogle.query($0)["showCompleted"] == "false" }
        #expect(openRequests.count == 2)
        #expect(openRequests.allSatisfy { FakeGoogle.query($0)["completedMin"] == nil })
        let doneRequest = try #require(google.requests.first { FakeGoogle.query($0)["showCompleted"] == "true" })
        #expect(FakeGoogle.query(doneRequest)["showHidden"] == "true")
        #expect(FakeGoogle.query(doneRequest)["completedMin"] == "2026-10-12T22:00:00Z")

        let openToday = try #require(tasks.first { $0.id == "open-today" })
        #expect(openToday.due == DateComponents(year: 2026, month: 10, day: 20))
        #expect(openToday.status == .needsAction)
        #expect(openToday.url?.absoluteString == "https://tasks.google.com/task/open-today")
        #expect(openToday.listId == "LIST_A")
        let ancient = try #require(tasks.first { $0.id == "open-ancient" })
        #expect(ancient.parentId == "open-today")
        #expect(TaskDateClassifier.bucket(ancient, for: today) == .overdue)
        let done = try #require(tasks.first { $0.id == "done-recent" })
        #expect(done.isCompleted)
        #expect(done.completedAt == date("2026-10-18T15:00:00Z"))
        #expect(tasks.first { $0.id == "open-undated" }?.due == nil)
    }

    @Test func mergeKeepsNewerVersion() {
        let older = TaskDTO(id: "x", title: "old", notes: nil, status: "needsAction", due: nil, completed: nil, position: nil, parent: nil, webViewLink: nil, updated: "2026-10-19T07:00:00.000Z", deleted: nil, hidden: nil)
        let newer = TaskDTO(id: "x", title: "new", notes: nil, status: "completed", due: nil, completed: "2026-10-19T08:00:00.000Z", position: nil, parent: nil, webViewLink: nil, updated: "2026-10-19T08:00:00.000Z", deleted: nil, hidden: nil)
        #expect(TasksService.merge([older], [newer]).map(\.title) == ["new"])
        #expect(TasksService.merge([newer], [older]).map(\.title) == ["new"])
    }
}
