import Foundation

enum GoogleError: LocalizedError, Equatable {
    case unauthorized
    case rateLimited(retryAfter: TimeInterval?)
    case server(status: Int)
    case http(status: Int)
    case offline
    case decoding(String)
    case transport(String)

    var errorDescription: String? {
        switch self {
        case .unauthorized: "Google rejected the sign-in. Reconnect Google."
        case .rateLimited: "Google is busy (rate limit). Dayblink tries again soon."
        case let .server(status): "Google had a temporary problem (HTTP \(status)). Try again."
        case let .http(status): "Google returned an error (HTTP \(status))."
        case .offline: "Offline."
        case .decoding: "Google sent data that Dayblink cannot read."
        case let .transport(message): message
        }
    }

    var isRetryable: Bool {
        switch self {
        case .rateLimited, .server: true
        default: false
        }
    }

    static func from(_ error: URLError) -> GoogleError {
        switch error.code {
        case .notConnectedToInternet, .networkConnectionLost, .cannotFindHost, .cannotConnectToHost,
             .timedOut, .dnsLookupFailed, .dataNotAllowed, .internationalRoamingOff:
            .offline
        default:
            .transport(error.localizedDescription)
        }
    }
}
