import Foundation
import Testing
@testable import Dayblink

struct APILogTests {
    @Test func endpointHidesIDsAndQueryValues() {
        let url = GoogleURL.make(CalendarService.base + "/calendars", ["me@example.com", "events"], query: [
            "timeMin": "2026-10-17T00:00:00+02:00", "pageToken": "SECRET_PAGE",
        ])
        let text = APILog.endpoint(url)
        #expect(text == "www.googleapis.com/calendar/v3/calendars/*/events?pageToken,timeMin")
        #expect(!text.contains("example.com"))
        #expect(!text.contains("SECRET_PAGE"))
    }

    @Test func endpointHidesTaskListAndTaskIDs() {
        let url = GoogleURL.make(TasksService.base + "/lists", ["LIST123", "tasks", "TASK456"])
        #expect(APILog.endpoint(url) == "tasks.googleapis.com/tasks/v1/lists/*/tasks/*")
    }

    @Test func endpointOfFixedPaths() {
        let lists = GoogleURL.make(TasksService.base + "/users/@me/lists", query: ["maxResults": "100"])
        #expect(APILog.endpoint(lists) == "tasks.googleapis.com/tasks/v1/users/@me/lists?maxResults")
        #expect(APILog.endpoint(nil) == "-")
    }

    @Test func errorSummaryFromGoogleErrorBody() {
        let body = Data(#"""
        {"error":{"code":400,"message":"Bad Request","status":"INVALID_ARGUMENT",
          "errors":[{"domain":"global","reason":"badRequest","message":"Bad Request"}]}}
        """#.utf8)
        #expect(APILog.errorSummary(body) == "INVALID_ARGUMENT/badRequest: Bad Request")
    }

    @Test func errorSummaryWithoutDetails() {
        let body = Data(#"{"error":{"code":403,"message":"Calendar API has not been used"}}"#.utf8)
        #expect(APILog.errorSummary(body) == "Calendar API has not been used")
    }

    @Test func errorSummaryIgnoresOtherBodiesAndIsShort() {
        #expect(APILog.errorSummary(Data("<html>400</html>".utf8)) == nil)
        #expect(APILog.errorSummary(Data()) == nil)
        let long = String(repeating: "x", count: 1000)
        let body = Data(#"{"error":{"message":"\#(long)"}}"#.utf8)
        #expect(APILog.errorSummary(body, maxLength: 10) == "xxxxxxxxxx…")
    }
}
