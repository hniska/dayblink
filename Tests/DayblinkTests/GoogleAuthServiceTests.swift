@preconcurrency import AppAuth
import Foundation
import Testing
@testable import Dayblink

/// Token refresh against a stubbed token endpoint (AppAuth uses `OIDURLSessionProvider`).
@MainActor
@Suite(.serialized)
final class GoogleAuthServiceTests {
    let store = InMemoryAuthStateStore()

    init() {
        OIDURLSessionProvider.setSession(StubURLProtocol.session())
    }

    deinit {
        OIDURLSessionProvider.setSession(.shared)
    }

    func makeService(_ state: OIDAuthState = AuthFixtures.authState()) throws -> GoogleAuthService {
        try store.save(state)
        return GoogleAuthService(config: AuthFixtures.config, store: store, session: StubURLProtocol.session())
    }

    var tokenRequests: [URLRequest] {
        StubURLProtocol.recorded.filter { $0.url == OAuthConfig.tokenEndpoint }
    }

    @Test func storedStateMeansSignedInAfterRestart() async throws {
        StubURLProtocol.reset { _ in .init(status: 500) }
        let service = try makeService()
        #expect(await service.state == .signedIn(email: "you@example.com"))
        #expect(try await service.validAccessToken() == "old-access")
        #expect(tokenRequests.isEmpty)
    }

    @Test func refreshWithoutRefreshTokenKeepsOldOneAndIsSaved() async throws {
        StubURLProtocol.reset { _ in .json(["access_token": "new-access", "expires_in": 3600, "token_type": "Bearer"]) }
        let service = try makeService()
        let token = try await service.validAccessToken(forceRefresh: true)
        #expect(token == "new-access")
        #expect(tokenRequests.count == 1)
        #expect(tokenRequests.first?.formBody["grant_type"] == "refresh_token")
        #expect(tokenRequests.first?.formBody["refresh_token"] == "refresh-1")
        // The state change delegate saved the refreshed state.
        let reloaded = try #require(try store.load())
        #expect(reloaded.lastTokenResponse?.accessToken == "new-access")
        #expect(reloaded.refreshToken == "refresh-1")
    }

    @Test func forceRefreshRefreshesEvenWhenTokenIsValid() async throws {
        StubURLProtocol.reset { _ in .json(["access_token": "forced", "expires_in": 3600, "token_type": "Bearer"]) }
        let service = try makeService(AuthFixtures.authState(expiresIn: 3600))
        #expect(try await service.validAccessToken(forceRefresh: false) == "old-access")
        #expect(tokenRequests.isEmpty)
        #expect(try await service.validAccessToken(forceRefresh: true) == "forced")
        #expect(tokenRequests.count == 1)
    }

    @Test func invalidGrantSignsOutWithExpiredReason() async throws {
        StubURLProtocol.reset { _ in .json(["error": "invalid_grant", "error_description": "Token has been expired or revoked."], status: 400) }
        let service = try makeService(AuthFixtures.authState(expiresIn: -60))
        await #expect(throws: AuthError.expired) {
            try await service.validAccessToken()
        }
        #expect(await service.state == .signedOut(.expired))
        #expect(try store.load() == nil)
    }

    @Test func concurrentCallsMakeOneRefreshRequest() async throws {
        StubURLProtocol.reset { _ in .json(["access_token": "shared", "expires_in": 3600, "token_type": "Bearer"], delay: 0.3) }
        let service = try makeService(AuthFixtures.authState(expiresIn: -60))
        async let a = service.validAccessToken()
        async let b = service.validAccessToken()
        let (ta, tb) = try await (a, b)
        #expect(ta == "shared")
        #expect(tb == "shared")
        #expect(tokenRequests.count == 1)
    }

    @Test func missingScopeIsNotSaved() async throws {
        StubURLProtocol.reset { _ in .init(status: 500) }
        let service = GoogleAuthService(config: AuthFixtures.config, store: store)
        let partial = AuthFixtures.authState(scope: "openid email https://www.googleapis.com/auth/tasks")
        #expect(throws: AuthError.missingScopes) { try service.accept(partial) }
        #expect(store.data == nil)
        #expect(await service.state == .signedOut(.missingScopes))
    }

    @Test func signOutRevokesAndDeletesState() async throws {
        StubURLProtocol.reset { _ in .init(status: 200) }
        let service = try makeService()
        var cleared = false
        service.onSignedOut = { cleared = true }
        try await service.signOut()
        let revoke = StubURLProtocol.recorded.first { $0.url == OAuthConfig.revocationEndpoint }
        #expect(revoke?.formBody["token"] == "refresh-1")
        #expect(store.data == nil)
        #expect(cleared)
        #expect(await service.state == .signedOut(.never))
    }

    @Test func invalidGrantDuringSyncShowsSignedOutInRepository() async throws {
        StubURLProtocol.reset { _ in .json(["error": "invalid_grant"], status: 400) }
        try store.save(AuthFixtures.authState(expiresIn: -60))
        let localStore = try LocalStore.make(inMemory: true)
        let (repo, _) = try LiveAgendaRepositoryTests.make(
            google: FakeGoogle(), store: localStore, authStore: store, now: Date()
        )
        #expect(repo.account == .signedIn(email: "you@example.com"))
        await repo.refresh()
        #expect(repo.account == .signedOut(.expired))
        #expect(store.data == nil)
    }
}
