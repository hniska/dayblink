@preconcurrency import AppAuth
import Foundation

/// Persists the AppAuth `OIDAuthState` (secure-coded archive).
@MainActor
protocol AuthStateStoring: AnyObject {
    func load() throws -> OIDAuthState?
    func save(_ state: OIDAuthState) throws
    func delete() throws
}

@MainActor
final class AuthStateStore: AuthStateStoring {
    static let defaultService = "se.niska.dayblink"
    private let keychain: Keychain

    init(service: String = AuthStateStore.defaultService) {
        keychain = Keychain(service: service, account: "google-auth-state")
    }

    func load() throws -> OIDAuthState? {
        guard let data = try keychain.read() else { return nil }
        return try NSKeyedUnarchiver.unarchivedObject(ofClass: OIDAuthState.self, from: data)
    }

    func save(_ state: OIDAuthState) throws {
        let data = try NSKeyedArchiver.archivedData(withRootObject: state, requiringSecureCoding: true)
        try keychain.write(data)
    }

    func delete() throws {
        try keychain.delete()
    }
}

/// In-memory store for tests and previews. Archives like the real store.
@MainActor
final class InMemoryAuthStateStore: AuthStateStoring {
    private(set) var data: Data?
    private(set) var saveCount = 0

    init() {}

    func load() throws -> OIDAuthState? {
        guard let data else { return nil }
        return try NSKeyedUnarchiver.unarchivedObject(ofClass: OIDAuthState.self, from: data)
    }

    func save(_ state: OIDAuthState) throws {
        data = try NSKeyedArchiver.archivedData(withRootObject: state, requiringSecureCoding: true)
        saveCount += 1
    }

    func delete() throws {
        data = nil
    }
}
