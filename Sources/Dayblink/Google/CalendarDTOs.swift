import Foundation

struct CalendarListPage: PagedResponse {
    struct Entry: Decodable, Sendable {
        let id: String
        let summary: String?
        let summaryOverride: String?
        let backgroundColor: String?
        let primary: Bool?
        let selected: Bool?
        let deleted: Bool?
    }

    let items: [Entry]?
    let nextPageToken: String?
}

struct EventsPage: PagedResponse {
    struct EventDateTime: Decodable, Sendable {
        let date: String?
        let dateTime: String?
        let timeZone: String?
    }

    struct Event: Decodable, Sendable {
        let id: String
        let status: String?
        let summary: String?
        let location: String?
        let htmlLink: String?
        let start: EventDateTime?
        let end: EventDateTime?
        let updated: String?
    }

    let items: [Event]?
    let nextPageToken: String?
    let timeZone: String?
}
