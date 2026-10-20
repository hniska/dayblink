import Foundation
import SwiftData

@Model
final class CachedEvent {
    /// `calendarId|eventId`
    @Attribute(.unique) var key: String
    var eventId: String
    var calendarId: String
    var title: String
    var start: Date
    var end: Date
    var isAllDay: Bool
    var timeZone: String?
    var location: String?
    var calendarColor: String?
    var calendarName: String?
    var url: String?
    var cachedAt: Date

    init(_ e: AgendaEvent, cachedAt: Date) {
        key = Self.key(calendarId: e.calendarId, eventId: e.id)
        eventId = e.id
        calendarId = e.calendarId
        title = e.title
        start = e.start
        end = e.end
        isAllDay = e.isAllDay
        timeZone = e.timeZone
        location = e.location
        calendarColor = e.calendarColor
        calendarName = e.calendarName
        url = e.url?.absoluteString
        self.cachedAt = cachedAt
    }

    static func key(calendarId: String, eventId: String) -> String { "\(calendarId)|\(eventId)" }

    var agendaEvent: AgendaEvent {
        AgendaEvent(
            id: eventId, calendarId: calendarId, title: title, start: start, end: end, isAllDay: isAllDay,
            timeZone: timeZone, location: location, calendarColor: calendarColor, calendarName: calendarName,
            url: url.flatMap(URL.init(string:))
        )
    }
}
