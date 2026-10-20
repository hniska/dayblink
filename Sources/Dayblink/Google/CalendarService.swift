import Foundation

struct CalendarService: Sendable {
    static let base = "https://www.googleapis.com/calendar/v3"
    let client: GoogleAPIClient

    func calendars() async throws -> [CalendarSource] {
        let entries = try await client.allPages(CalendarListPage.self) { token in
            GoogleURL.make(Self.base + "/users/me/calendarList", query: ["pageToken": token, "maxResults": "250"])
        }
        return entries.filter { $0.deleted != true }.map {
            CalendarSource(
                id: $0.id,
                name: $0.summaryOverride ?? $0.summary ?? $0.id,
                color: $0.backgroundColor,
                isPrimary: $0.primary ?? false,
                isSelected: $0.primary ?? false
            )
        }
    }

    /// Fetch window for a day: day −3 … day +7 (inclusive), as local midnights.
    static func window(around day: AgendaDay) -> DateInterval {
        DateInterval(start: day.adding(days: -3).start, end: day.adding(days: 8).start)
    }

    func events(calendar source: CalendarSource, window: DateInterval, timeZone: TimeZone) async throws -> [AgendaEvent] {
        let items = try await client.allPages(EventsPage.self) { token in
            GoogleURL.make(Self.base + "/calendars", [source.id, "events"], query: [
                "singleEvents": "true",
                "orderBy": "startTime",
                "showDeleted": "false",
                "maxResults": "250",
                "timeMin": GoogleURL.rfc3339(window.start, timeZone: timeZone),
                "timeMax": GoogleURL.rfc3339(window.end, timeZone: timeZone),
                "pageToken": token,
            ])
        }
        return items.compactMap { Self.map($0, source: source) }
    }

    static func map(_ e: EventsPage.Event, source: CalendarSource) -> AgendaEvent? {
        guard e.status != "cancelled", let start = e.start, let end = e.end else { return nil }
        let isAllDay = start.date != nil
        guard let s = parse(start, allDay: isAllDay), let en = parse(end, allDay: isAllDay) else { return nil }
        return AgendaEvent(
            id: e.id,
            calendarId: source.id,
            title: e.summary?.isEmpty == false ? e.summary! : "(No title)",
            start: s,
            end: max(s, en),
            isAllDay: isAllDay,
            timeZone: start.timeZone,
            location: e.location,
            calendarColor: source.color,
            calendarName: source.name,
            url: e.htmlLink.flatMap(URL.init(string:))
        )
    }

    private static func parse(_ t: EventsPage.EventDateTime, allDay: Bool) -> Date? {
        if allDay {
            guard let c = t.date.flatMap(TaskDue.parse) else { return nil }
            return AgendaEvent.floatingDate(year: c.year!, month: c.month!, day: c.day!)
        }
        return t.dateTime.flatMap(GoogleDateParser.instant)
    }
}
