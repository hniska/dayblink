import Foundation
import OSLog

/// Log helpers for Google API calls. They never return titles, notes, tokens or IDs.
enum APILog {
    static let logger = Logger(subsystem: "se.niska.dayblink", category: "api")

    /// Fixed path segments of the Calendar and Tasks APIs. All other segments are IDs.
    private static let knownSegments: Set<String> = [
        "calendar", "v3", "users", "me", "@me", "calendarList", "calendars", "events",
        "tasks", "v1", "lists",
    ]

    /// Host and path with IDs replaced by `*`, then the query parameter names (not the values).
    /// Example: `www.googleapis.com/calendar/v3/calendars/*/events?maxResults,timeMax,timeMin`.
    static func endpoint(_ url: URL?) -> String {
        guard let url, let components = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return "-" }
        let path = components.percentEncodedPath
            .split(separator: "/", omittingEmptySubsequences: true)
            .map { knownSegments.contains(String($0)) ? String($0) : "*" }
            .joined(separator: "/")
        var result = (components.host ?? "-") + "/" + path
        let names = (components.queryItems ?? []).map(\.name).sorted()
        if !names.isEmpty { result += "?" + names.joined(separator: ",") }
        return result
    }

    /// Google's error reason and message from an error response body, for example
    /// `INVALID_ARGUMENT/badRequest: Bad Request`. Nil if the body is not a Google error.
    static func errorSummary(_ data: Data, maxLength: Int = 300) -> String? {
        struct Body: Decodable {
            struct Detail: Decodable { let reason: String?; let message: String? }
            struct Err: Decodable { let status: String?; let message: String?; let errors: [Detail]? }
            let error: Err
        }
        guard let body = try? JSONDecoder().decode(Body.self, from: data) else { return nil }
        let kind = [body.error.status, body.error.errors?.first?.reason].compactMap { $0 }.joined(separator: "/")
        let message = body.error.errors?.first?.message ?? body.error.message ?? ""
        let summary = kind.isEmpty ? message : "\(kind): \(message)"
        return summary.count > maxLength ? String(summary.prefix(maxLength)) + "…" : summary
    }
}
