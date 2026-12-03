import Foundation
import Testing
@testable import Dayblink

actor FakeAuth: GoogleAuthProviding {
    var tokens: [String]
    private(set) var calls: [Bool] = []

    init(tokens: [String]) { self.tokens = tokens }

    var state: AccountStatus { .signedIn(email: "you@example.com") }
    func signIn() async throws {}
    func signOut() async throws {}

    func validAccessToken(forceRefresh: Bool) async throws -> String {
        calls.append(forceRefresh)
        if forceRefresh, tokens.count > 1 { tokens.removeFirst() }
        return tokens[0]
    }
}

final class FakeTransport: HTTPTransport, @unchecked Sendable {
    typealias Handler = (URLRequest) throws -> (Int, [String: String], Data)
    private let lock = NSLock()
    private var handler: Handler
    private(set) var requests: [URLRequest] = []

    init(_ handler: @escaping Handler) { self.handler = handler }

    var recorded: [URLRequest] { lock.withLock { requests } }

    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let (status, headers, data) = try lock.withLock {
            requests.append(request)
            return try handler(request)
        }
        return (data, HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: headers)!)
    }
}

struct GoogleAPIClientTests {
    struct Echo: Decodable, Equatable { let ok: Bool }
    let url = URL(string: "https://www.googleapis.com/test")!

    @Test func addsBearerToken() async throws {
        let auth = FakeAuth(tokens: ["t1"])
        let transport = FakeTransport { _ in (200, [:], Data(#"{"ok":true}"#.utf8)) }
        let client = GoogleAPIClient(auth: auth, transport: transport)
        let result: Echo = try await client.get(url)
        #expect(result == Echo(ok: true))
        #expect(transport.recorded.first?.value(forHTTPHeaderField: "Authorization") == "Bearer t1")
    }

    @Test func retriesOnceWithForcedRefreshAfter401() async throws {
        let auth = FakeAuth(tokens: ["stale", "fresh"])
        let transport = FakeTransport { request in
            request.value(forHTTPHeaderField: "Authorization") == "Bearer fresh"
                ? (200, [:], Data(#"{"ok":true}"#.utf8))
                : (401, [:], Data())
        }
        let client = GoogleAPIClient(auth: auth, transport: transport)
        let _: Echo = try await client.get(url)
        #expect(await auth.calls == [false, true])
        #expect(transport.recorded.map { $0.value(forHTTPHeaderField: "Authorization") } == ["Bearer stale", "Bearer fresh"])
    }

    @Test func secondUnauthorizedThrows() async throws {
        let auth = FakeAuth(tokens: ["a", "b"])
        let transport = FakeTransport { _ in (401, [:], Data()) }
        let client = GoogleAPIClient(auth: auth, transport: transport)
        await #expect(throws: GoogleError.unauthorized) { let _: Echo = try await client.get(url) }
        #expect(transport.recorded.count == 2)
    }

    @Test func mapsErrors() async throws {
        let cases: [(Int, [String: String], GoogleError)] = [
            (429, ["Retry-After": "7"], .rateLimited(retryAfter: 7)),
            (503, [:], .server(status: 503)),
            (404, [:], .http(status: 404)),
        ]
        for (status, headers, expected) in cases {
            let client = GoogleAPIClient(auth: FakeAuth(tokens: ["t"]), transport: FakeTransport { _ in (status, headers, Data()) })
            await #expect(throws: expected) { let _: Echo = try await client.get(url) }
        }
        let offline = GoogleAPIClient(auth: FakeAuth(tokens: ["t"]), transport: FakeTransport { _ in throw URLError(.notConnectedToInternet) })
        await #expect(throws: GoogleError.offline) { let _: Echo = try await offline.get(url) }
        let bad = GoogleAPIClient(auth: FakeAuth(tokens: ["t"]), transport: FakeTransport { _ in (200, [:], Data("{".utf8)) })
        await #expect(throws: GoogleError.self) { let _: Echo = try await bad.get(url) }
    }
}
