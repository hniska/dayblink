import Foundation
import SwiftData

@Model
final class SyncStateRecord {
    /// For example `calendars`, `taskLists`, `events|<calendarId>`, `tasks|<listId>`.
    @Attribute(.unique) var resourceId: String
    var lastSuccess: Date?
    var lastAttempt: Date?
    var lastError: String?
    /// Date range with cached events (events only).
    var coveredFrom: Date?
    var coveredTo: Date?

    init(resourceId: String) {
        self.resourceId = resourceId
    }
}
