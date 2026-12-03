@preconcurrency import AppAuth
import Foundation
import Testing
@testable import Dayblink

struct OAuthConfigTests {
    let config = OAuthConfig(clientID: "cid.apps.googleusercontent.com", clientSecret: "secret")

    @Test func requestHasExactlyTheFiveScopes() throws {
        let request = config.authorizationRequest(redirectURL: URL(string: "http://127.0.0.1:5555/")!)
        let scopes = try #require(request.scope).split(separator: " ").map(String.init)
        #expect(scopes == [
            "openid",
            "email",
            "https://www.googleapis.com/auth/calendar.calendarlist.readonly",
            "https://www.googleapis.com/auth/calendar.events.readonly",
            "https://www.googleapis.com/auth/tasks",
        ])
    }

    @Test func requestUsesOfflineConsentAndS256() throws {
        let request = config.authorizationRequest(redirectURL: URL(string: "http://127.0.0.1:5555/")!)
        #expect(request.additionalParameters?["access_type"] == "offline")
        #expect(request.additionalParameters?["prompt"] == "consent")
        #expect(request.codeChallengeMethod == OIDOAuthorizationRequestCodeChallengeMethodS256)
        #expect(request.codeVerifier != nil)
        #expect(request.responseType == OIDResponseTypeCode)
        let url = try #require(request.externalUserAgentRequestURL())
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        #expect(url.host == "accounts.google.com")
        #expect(items.contains(URLQueryItem(name: "code_challenge_method", value: "S256")))
        #expect(items.contains(URLQueryItem(name: "redirect_uri", value: "http://127.0.0.1:5555/")))
    }

    @Test func missingScopeIsDetected() {
        let all = OAuthConfig.scopes.joined(separator: " ")
            .replacingOccurrences(of: " email", with: " https://www.googleapis.com/auth/userinfo.email")
        #expect(OAuthConfig.missingScopes(granted: all).isEmpty)
        let noTasks = "openid https://www.googleapis.com/auth/calendar.calendarlist.readonly https://www.googleapis.com/auth/calendar.events.readonly"
        #expect(OAuthConfig.missingScopes(granted: noTasks) == ["https://www.googleapis.com/auth/tasks"])
        #expect(OAuthConfig.missingScopes(granted: nil).count == 3)
    }

    @Test func emailFromIDToken() {
        let token = AuthFixtures.idToken(email: "a@example.com")
        #expect(GoogleAuthService.email(fromIDToken: token) == "a@example.com")
        #expect(GoogleAuthService.email(fromIDToken: "bad") == nil)
    }
}

@MainActor
struct AuthStateStoreTests {
    @Test func keychainRoundTrip() throws {
        let store = AuthStateStore(service: "se.niska.dayblink.tests.\(UUID().uuidString)")
        defer { try? store.delete() }
        #expect(try store.load() == nil)
        let state = AuthFixtures.authState(accessToken: "at-1", refreshToken: "rt-1")
        try store.save(state)
        let loaded = try #require(try store.load())
        #expect(loaded.lastTokenResponse?.accessToken == "at-1")
        #expect(loaded.refreshToken == "rt-1")
        // Second save updates the existing item.
        try store.save(AuthFixtures.authState(accessToken: "at-2", refreshToken: "rt-1"))
        #expect(try store.load()?.lastTokenResponse?.accessToken == "at-2")
        try store.delete()
        #expect(try store.load() == nil)
    }
}

enum AuthFixtures {
    static let config = OAuthConfig(clientID: "cid.apps.googleusercontent.com", clientSecret: "secret")

    static func idToken(email: String) -> String {
        func b64(_ s: String) -> String {
            Data(s.utf8).base64EncodedString()
                .replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_")
                .replacingOccurrences(of: "=", with: "")
        }
        return "\(b64(#"{"alg":"none"}"#)).\(b64(#"{"email":"\#(email)","sub":"1"}"#)).sig"
    }

    static func authState(
        accessToken: String = "old-access",
        refreshToken: String = "refresh-1",
        expiresIn: Int = 3600,
        scope: String = OAuthConfig.scopes.joined(separator: " ")
    ) -> OIDAuthState {
        let request = config.authorizationRequest(redirectURL: URL(string: "http://127.0.0.1:5555/")!)
        let authResponse = OIDAuthorizationResponse(
            request: request,
            parameters: ["code": "code-1" as NSString, "state": request.state! as NSString]
        )
        let tokenRequest = authResponse.tokenExchangeRequest()!
        let tokenResponse = OIDTokenResponse(request: tokenRequest, parameters: [
            "access_token": accessToken as NSString,
            "expires_in": NSNumber(value: expiresIn),
            "refresh_token": refreshToken as NSString,
            "token_type": "Bearer" as NSString,
            "scope": scope as NSString,
            "id_token": idToken(email: "you@example.com") as NSString,
        ])
        return OIDAuthState(authorizationResponse: authResponse, tokenResponse: tokenResponse, registrationResponse: nil)
    }
}
