@preconcurrency import AppAuth
import AppKit
import OSLog

private let log = Logger(subsystem: "se.niska.dayblink", category: "auth")

/// Google sign-in with AppAuth: system browser, loopback redirect on 127.0.0.1, PKCE S256.
/// `@MainActor` because AppAuth objects are not `Sendable`.
@MainActor
final class GoogleAuthService: NSObject, GoogleAuthProviding {
    private let config: OAuthConfig
    private let store: AuthStateStoring
    private let session: URLSession
    private var authState: OIDAuthState?
    private var redirectHandler: OIDRedirectHTTPHandler?
    private(set) var currentState: AccountStatus = .signedOut(.never)
    /// Called on every state change (for the UI) and after sign-out (to delete the cache).
    var onStateChange: ((AccountStatus) -> Void)?
    var onSignedOut: (() async -> Void)?

    init(config: OAuthConfig, store: AuthStateStoring, session: URLSession = .shared) {
        self.config = config
        self.store = store
        self.session = session
        super.init()
        loadStoredState()
    }

    var state: AccountStatus { currentState }

    // MARK: - Stored state

    private func loadStoredState() {
        do {
            guard let stored = try store.load(), stored.isAuthorized, stored.refreshToken != nil else {
                log.info("No stored sign-in")
                return
            }
            adopt(stored)
            log.info("Loaded the stored sign-in")
        } catch {
            log.error("Could not load the stored auth state: \(error.localizedDescription, privacy: .public)")
        }
    }

    private func adopt(_ state: OIDAuthState) {
        state.stateChangeDelegate = self
        state.errorDelegate = self
        authState = state
        setState(.signedIn(email: Self.email(from: state) ?? "Google account"))
    }

    private func setState(_ state: AccountStatus) {
        currentState = state
        onStateChange?(state)
    }

    // MARK: - Sign in

    func signIn() async throws {
        guard config.isConfigured else {
            log.error("Sign-in stopped: this build has no Google client ID")
            throw AuthError.notConfigured
        }
        let handler = OIDRedirectHTTPHandler(successURL: URL(string: "https://www.google.com/")!)
        redirectHandler = handler
        defer {
            handler.cancelHTTPListener()
            redirectHandler = nil
        }
        var listenerError: NSError?
        // Port 0 → random free port; AppAuth binds to INADDR_LOOPBACK only.
        let redirectURL = handler.startHTTPListener(&listenerError)
        if let listenerError {
            log.error("Sign-in stopped: loopback listener failed: \(listenerError.localizedDescription, privacy: .public)")
            throw AuthError.failed(listenerError.localizedDescription)
        }
        log.info("Sign-in started; browser opens, redirect to port \(redirectURL.port ?? 0)")

        let request = config.authorizationRequest(redirectURL: redirectURL)
        setState(.signingIn)
        let newState: OIDAuthState
        do {
            newState = try await withCheckedThrowingContinuation { continuation in
                handler.currentAuthorizationFlow = OIDAuthState.authState(
                    byPresenting: request,
                    externalUserAgent: SystemBrowserUserAgent()
                ) { state, error in
                    if let state {
                        continuation.resume(returning: state)
                    } else {
                        continuation.resume(throwing: error ?? AuthError.failed("Sign-in failed."))
                    }
                }
            }
        } catch {
            setState(.signedOut(.never))
            let nsError = error as NSError
            if nsError.domain == OIDGeneralErrorDomain,
               nsError.code == OIDErrorCode.userCanceledAuthorizationFlow.rawValue {
                log.info("Sign-in cancelled")
                throw AuthError.cancelled
            }
            log.error("Sign-in failed: \(Self.describe(error), privacy: .public)")
            throw error
        }
        NSApp.activate(ignoringOtherApps: true)
        try accept(newState)
    }

    /// Checks scopes, then saves and uses the new state.
    func accept(_ newState: OIDAuthState) throws {
        let granted = newState.lastTokenResponse?.scope ?? newState.scope
        let missing = OAuthConfig.missingScopes(granted: granted)
        guard missing.isEmpty else {
            log.error("Sign-in refused: scopes not granted: \(missing.sorted().joined(separator: " "), privacy: .public)")
            setState(.signedOut(.missingScopes))
            throw AuthError.missingScopes
        }
        try store.save(newState)
        adopt(newState)
        log.info("Signed in; all required scopes granted")
    }

    // MARK: - Tokens

    func validAccessToken(forceRefresh: Bool = false) async throws -> String {
        guard let authState else { throw AuthError.notSignedIn }
        if forceRefresh { authState.setNeedsTokenRefresh() }
        do {
            return try await withCheckedThrowingContinuation { continuation in
                // AppAuth refreshes shortly before expiry and queues actions during a refresh.
                authState.performAction { accessToken, _, error in
                    if let accessToken {
                        continuation.resume(returning: accessToken)
                    } else {
                        continuation.resume(throwing: error ?? AuthError.failed("No access token."))
                    }
                }
            }
        } catch {
            if Self.isInvalidGrant(error) {
                log.error("Token refresh refused (invalid_grant); sign-in expired")
                expire()
                throw AuthError.expired
            }
            log.error("Could not get an access token: \(Self.describe(error), privacy: .public)")
            throw error
        }
    }

    nonisolated static func isInvalidGrant(_ error: Error) -> Bool {
        let e = error as NSError
        return e.domain == OIDOAuthTokenErrorDomain && e.code == OIDErrorCodeOAuth.invalidGrant.rawValue
    }

    private func expire() {
        guard authState != nil else { return }
        authState = nil
        try? store.delete()
        setState(.signedOut(.expired))
    }

    // MARK: - Sign out

    func signOut() async throws {
        if let token = authState?.refreshToken {
            var request = URLRequest(url: OAuthConfig.revocationEndpoint)
            request.httpMethod = "POST"
            request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
            request.httpBody = "token=\(token)".data(using: .utf8)
            // Best effort: sign-out continues when revocation fails.
            _ = try? await session.data(for: request)
        }
        authState = nil
        try store.delete()
        log.info("Signed out")
        setState(.signedOut(.never))
        await onSignedOut?()
    }

    /// Error domain, code and text. AppAuth puts Google's OAuth error (for example `access_denied`) in the text.
    nonisolated static func describe(_ error: Error) -> String {
        let e = error as NSError
        return "\(e.domain) \(e.code): \(e.localizedDescription)"
    }

    // MARK: - ID token

    static func email(from state: OIDAuthState) -> String? {
        guard let idToken = state.lastTokenResponse?.idToken else { return nil }
        return email(fromIDToken: idToken)
    }

    nonisolated static func email(fromIDToken token: String) -> String? {
        let parts = token.split(separator: ".")
        guard parts.count >= 2 else { return nil }
        var base64 = parts[1].replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        base64 += String(repeating: "=", count: (4 - base64.count % 4) % 4)
        guard let data = Data(base64Encoded: base64),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        return json["email"] as? String
    }
}

extension GoogleAuthService: OIDAuthStateChangeDelegate, OIDAuthStateErrorDelegate {
    nonisolated func didChange(_ state: OIDAuthState) {
        // Save after every change (also after each refresh).
        onMain {
            guard state === self.authState else { return }
            do { try self.store.save(state) } catch {
                log.error("Could not save the auth state: \(error.localizedDescription, privacy: .public)")
            }
        }
    }

    nonisolated func authState(_ state: OIDAuthState, didEncounterAuthorizationError error: any Error) {
        let invalidGrant = Self.isInvalidGrant(error)
        log.error("Authorization error (invalid_grant: \(invalidGrant)): \(Self.describe(error), privacy: .public)")
        onMain {
            guard state === self.authState, invalidGrant else { return }
            self.expire()
        }
    }

    /// AppAuth uses the main queue for callbacks by default. Do not assume it.
    nonisolated private func onMain(_ body: @escaping @MainActor () -> Void) {
        if Thread.isMainThread {
            MainActor.assumeIsolated(body)
        } else {
            DispatchQueue.main.async { MainActor.assumeIsolated(body) }
        }
    }
}
