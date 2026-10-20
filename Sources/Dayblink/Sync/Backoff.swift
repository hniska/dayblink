import Foundation

/// Exponential backoff with jitter for 429 and 5xx: 2 s, 4 s, 8 s … at most 60 s.
/// `Retry-After` from the server wins when it is present.
struct Backoff: Sendable {
    var base: TimeInterval = 2
    var maximum: TimeInterval = 60
    var maxAttempts = 4
    var jitter: @Sendable () -> Double = { Double.random(in: 0.8...1.2) }
    var sleep: @Sendable (TimeInterval) async throws -> Void = { try await Task.sleep(for: .seconds($0)) }

    func delay(attempt: Int, retryAfter: TimeInterval?) -> TimeInterval {
        if let retryAfter { return min(max(retryAfter, 0), maximum) }
        return min(base * pow(2, Double(attempt)) * jitter(), maximum)
    }

    func run<T: Sendable>(_ operation: @Sendable () async throws -> T) async throws -> T {
        var attempt = 0
        while true {
            do {
                return try await operation()
            } catch let error as GoogleError where error.isRetryable && attempt + 1 < maxAttempts {
                var retryAfter: TimeInterval?
                if case let .rateLimited(value) = error { retryAfter = value }
                try await sleep(delay(attempt: attempt, retryAfter: retryAfter))
                attempt += 1
            }
        }
    }
}
