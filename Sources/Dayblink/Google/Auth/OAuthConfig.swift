@preconcurrency import AppAuth
import Foundation

struct OAuthConfig: Sendable {
    static let authorizationEndpoint = URL(string: "https://accounts.google.com/o/oauth2/v2/auth")!
    static let tokenEndpoint = URL(string: "https://oauth2.googleapis.com/token")!
    static let revocationEndpoint = URL(string: "https://oauth2.googleapis.com/revoke")!

    /// Exact scope strings. `openid` and `email` have no URL prefix.
    static let scopes = [
        "openid", // ID token
        "email", // show the account in Settings
        "https://www.googleapis.com/auth/calendar.calendarlist.readonly", // find the user's calendars
        "https://www.googleapis.com/auth/calendar.events.readonly", // read events
        "https://www.googleapis.com/auth/tasks", // read, create, complete tasks
    ]

    /// Scopes that must be granted. Google returns `email` as `…/userinfo.email`, so it is not checked.
    static let requiredAPIScopes: Set<String> = [
        "https://www.googleapis.com/auth/calendar.calendarlist.readonly",
        "https://www.googleapis.com/auth/calendar.events.readonly",
        "https://www.googleapis.com/auth/tasks",
    ]

    let clientID: String
    let clientSecret: String

    var isConfigured: Bool {
        !clientID.isEmpty && !clientSecret.isEmpty && !clientID.contains("1234567890-abcdefg")
    }

    static func fromBundle(_ bundle: Bundle = .main) -> OAuthConfig {
        OAuthConfig(
            clientID: (bundle.object(forInfoDictionaryKey: "GoogleClientID") as? String) ?? "",
            clientSecret: (bundle.object(forInfoDictionaryKey: "GoogleClientSecret") as? String) ?? ""
        )
    }

    static let serviceConfiguration = OIDServiceConfiguration(
        authorizationEndpoint: authorizationEndpoint,
        tokenEndpoint: tokenEndpoint
    )

    /// Authorization request with PKCE S256 (AppAuth default), offline access and forced consent.
    func authorizationRequest(redirectURL: URL) -> OIDAuthorizationRequest {
        OIDAuthorizationRequest(
            configuration: Self.serviceConfiguration,
            clientId: clientID,
            clientSecret: clientSecret,
            scopes: Self.scopes,
            redirectURL: redirectURL,
            responseType: OIDResponseTypeCode,
            additionalParameters: ["access_type": "offline", "prompt": "consent"]
        )
    }

    /// Required scopes that are missing in a space-separated granted scope string.
    static func missingScopes(granted: String?) -> Set<String> {
        let grantedSet = Set((granted ?? "").split(separator: " ").map(String.init))
        return requiredAPIScopes.subtracting(grantedSet)
    }
}
