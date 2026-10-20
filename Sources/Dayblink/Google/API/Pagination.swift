import Foundation

protocol PagedResponse: Decodable, Sendable {
    associatedtype Item: Decodable & Sendable
    var items: [Item]? { get }
    var nextPageToken: String? { get }
}

extension GoogleAPIClient {
    /// Fetches all pages. All-or-nothing: if one page fails, the whole call fails.
    func allPages<Page: PagedResponse>(
        _ type: Page.Type,
        maxPages: Int = 50,
        url: (_ pageToken: String?) -> URL
    ) async throws -> [Page.Item] {
        var items: [Page.Item] = []
        var token: String?
        for _ in 0..<maxPages {
            try Task.checkCancellation()
            let page: Page = try await get(url(token))
            items += page.items ?? []
            guard let next = page.nextPageToken, !next.isEmpty else { return items }
            token = next
        }
        throw GoogleError.transport("Too many pages.")
    }
}

enum GoogleURL {
    /// Builds a URL from a base, path segments (percent-encoded here) and query items.
    static func make(_ base: String, _ segments: [String] = [], query: [String: String?] = [:]) -> URL {
        var allowed = CharacterSet.urlPathAllowed
        allowed.remove(charactersIn: "/?#@:+&=")
        var components = URLComponents(string: base)!
        components.percentEncodedPath += segments
            .map { "/" + ($0.addingPercentEncoding(withAllowedCharacters: allowed) ?? $0) }
            .joined()
        let items = query.compactMap { key, value in value.map { URLQueryItem(name: key, value: $0) } }
            .sorted { $0.name < $1.name }
        if !items.isEmpty {
            components.queryItems = items
            // URLComponents keeps "+" as is, but Google reads it as a space (form encoding).
            // Without this, a time offset such as "+02:00" becomes " 02:00" and Google returns HTTP 400.
            components.percentEncodedQuery = components.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
        }
        return components.url!
    }

    /// RFC 3339 with the offset of the given time zone, for example `2026-10-17T00:00:00+02:00`.
    static func rfc3339(_ date: Date, timeZone: TimeZone) -> String {
        let f = ISO8601DateFormatter()
        f.timeZone = timeZone
        f.formatOptions = [.withInternetDateTime]
        return f.string(from: date)
    }
}
