import Foundation

enum RefreshPolicy {
    static let activeInterval: TimeInterval = 5 * 60
    static let idleInterval: TimeInterval = 30 * 60
    static let activeWindow: TimeInterval = 15 * 60
    static let staleOnOpen: TimeInterval = 2 * 60

    /// Every 5 min while the panel was used in the last 15 min, otherwise every 30 min.
    static func interval(lastPanelUse: Date?, now: Date) -> TimeInterval {
        guard let lastPanelUse, now.timeIntervalSince(lastPanelUse) <= activeWindow else { return idleInterval }
        return activeInterval
    }

    static func shouldRefreshOnOpen(lastSuccess: Date?, now: Date) -> Bool {
        guard let lastSuccess else { return true }
        return now.timeIntervalSince(lastSuccess) > staleOnOpen
    }

    static func isDue(lastAttempt: Date?, lastPanelUse: Date?, now: Date) -> Bool {
        guard let lastAttempt else { return true }
        return now.timeIntervalSince(lastAttempt) >= interval(lastPanelUse: lastPanelUse, now: now)
    }
}
