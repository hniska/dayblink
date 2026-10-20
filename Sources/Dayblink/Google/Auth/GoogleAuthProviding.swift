import Foundation

/// The rest of the app knows only this protocol.
protocol GoogleAuthProviding: Sendable {
    var state: AccountStatus { get async }
    func signIn() async throws
    func validAccessToken(forceRefresh: Bool) async throws -> String
    func signOut() async throws
}

extension GoogleAuthProviding {
    func validAccessToken() async throws -> String {
        try await validAccessToken(forceRefresh: false)
    }
}

enum AuthError: LocalizedError, Equatable {
    case notConfigured
    case notSignedIn
    case expired
    case missingScopes
    case cancelled
    case failed(String)

    var errorDescription: String? {
        switch self {
        case .notConfigured: "This build has no Google client ID. See \"Use your own OAuth client\" in the README."
        case .notSignedIn: "Not connected to Google."
        case .expired: "Google sign-in expired. Reconnect Google."
        case .missingScopes: "Dayblink needs access to Calendar and Tasks."
        case .cancelled: "Sign-in was cancelled."
        case let .failed(message): message
        }
    }
}
