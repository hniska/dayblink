import Foundation
@testable import Dayblink

private final class FixtureToken {}

enum Fixture {
    static func data(_ name: String) -> Data {
        let url = Bundle(for: FixtureToken.self).url(forResource: name, withExtension: "json")!
        return try! Data(contentsOf: url)
    }
}

/// A stub of the Google Calendar and Tasks APIs, built from the JSON fixtures.
final class FakeGoogle: HTTPTransport, @unchecked Sendable {
    typealias Reply = (Int, [String: String], Data)
    private let lock = NSLock()
    private var _requests: [URLRequest] = []
    /// Return a reply to replace the normal route.
    var override: ((URLRequest) -> Reply?)?
    var offline = false
    /// Tasks created with POST. They show in the next LIST_A open-tasks response.
    private var created: [[String: Any]] = []

    var requests: [URLRequest] { lock.withLock { _requests } }

    func requests(pathContaining s: String) -> [URLRequest] {
        requests.filter { $0.url!.path.contains(s) }
    }

    func reset() { lock.withLock { _requests = [] } }

    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        lock.withLock { _requests.append(request) }
        if offline { throw URLError(.notConnectedToInternet) }
        let (status, headers, data) = override?(request) ?? route(request)
        return (data, HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: headers)!)
    }

    static func query(_ request: URLRequest) -> [String: String] {
        let items = URLComponents(url: request.url!, resolvingAgainstBaseURL: false)?.queryItems ?? []
        return Dictionary(items.map { ($0.name, $0.value ?? "") }, uniquingKeysWith: { a, _ in a })
    }

    private func route(_ request: URLRequest) -> Reply {
        let path = request.url!.path
        let q = Self.query(request)
        let empty = Data(#"{"items":[]}"#.utf8)
        func ok(_ name: String) -> Reply { (200, [:], Fixture.data(name)) }

        if path.hasSuffix("/users/me/calendarList") {
            return ok(q["pageToken"] == "CAL_PAGE_2" ? "calendarList-page2" : "calendarList-page1")
        }
        if path.contains("/calendar/v3/calendars/") && path.hasSuffix("/events") {
            guard path.contains("/calendars/me@example.com/") else { return (200, [:], empty) }
            return ok(q["pageToken"] == "EV_PAGE_2" ? "events-page2" : "events-page1")
        }
        if path.hasSuffix("/users/@me/lists") {
            return ok("tasklists")
        }
        if path.contains("/tasks/v1/lists/") && request.httpMethod == "POST" {
            let body = (try? JSONSerialization.jsonObject(with: request.httpBody ?? Data())) as? [String: Any] ?? [:]
            var task: [String: Any] = ["id": "server-\(created.count + 1)", "status": "needsAction", "updated": "2026-10-20T08:00:00.000Z"]
            task["title"] = body["title"]
            task["due"] = body["due"]
            created.append(task)
            return (200, [:], try! JSONSerialization.data(withJSONObject: task))
        }
        if path.contains("/tasks/v1/lists/") && request.httpMethod == "PATCH" {
            let body = (try? JSONSerialization.jsonObject(with: request.httpBody ?? Data())) as? [String: Any] ?? [:]
            let id = request.url!.lastPathComponent
            var task: [String: Any] = ["id": id, "title": "Patched", "status": body["status"] ?? "needsAction", "updated": "2026-10-20T08:00:00.000Z"]
            if body["status"] as? String == "completed" { task["completed"] = "2026-10-20T08:00:00.000Z" }
            task["due"] = "2026-10-20T00:00:00.000Z"
            return (200, [:], try! JSONSerialization.data(withJSONObject: task))
        }
        if path.contains("/tasks/v1/lists/") && path.hasSuffix("/tasks") {
            guard path.contains("/lists/LIST_A/") else { return (200, [:], empty) }
            if q["showCompleted"] == "false" {
                if q["pageToken"] != "TASK_PAGE_2" { return ok("tasks-open-page1") }
                var json = try! JSONSerialization.jsonObject(with: Fixture.data("tasks-open-page2")) as! [String: Any]
                json["items"] = (json["items"] as? [[String: Any]] ?? []) + created
                return (200, [:], try! JSONSerialization.data(withJSONObject: json))
            }
            return (200, [:], Self.filterCompleted(Fixture.data("tasks-completed"), completedMin: q["completedMin"]))
        }
        return (404, [:], Data())
    }

    /// Like the server: `completedMin` removes tasks completed earlier, and all open tasks.
    static func filterCompleted(_ data: Data, completedMin: String?) -> Data {
        guard let min = completedMin.flatMap(GoogleDateParser.instant) else { return data }
        var json = try! JSONSerialization.jsonObject(with: data) as! [String: Any]
        let items = (json["items"] as? [[String: Any]] ?? []).filter { item in
            guard let completed = (item["completed"] as? String).flatMap(GoogleDateParser.instant) else { return false }
            return completed >= min
        }
        json["items"] = items
        return try! JSONSerialization.data(withJSONObject: json)
    }
}
