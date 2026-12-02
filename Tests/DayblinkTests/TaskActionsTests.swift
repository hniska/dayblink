import Foundation
import Testing
@testable import Dayblink

@MainActor
struct TaskActionsTests {
    let now = date("2026-10-20T08:00:00Z")

    func signedInRepo(google: FakeGoogle, online: Bool = true) async throws -> LiveAgendaRepository {
        let store = try LocalStore.make(inMemory: true)
        let authStore = InMemoryAuthStateStore()
        try authStore.save(AuthFixtures.authState())
        let (repo, _) = try LiveAgendaRepositoryTests.make(google: google, store: store, authStore: authStore, online: online, now: now)
        if online { await repo.refresh() } else {
            try await store.replaceTasks(listID: "LIST_A", tasks: [makeTask("open-today", due: "2026-10-20T00:00:00.000Z", list: "LIST_A")], now: now)
            await repo.reload()
        }
        google.reset()
        return repo
    }

    func json(_ request: URLRequest) -> [String: Any] {
        (try? JSONSerialization.jsonObject(with: request.httpBody ?? Data())) as? [String: Any] ?? [:]
    }

    @Test func completeSendsPatchWithStatus() async throws {
        let google = FakeGoogle()
        let repo = try await signedInRepo(google: google)
        try await repo.setCompleted(true, taskID: "open-today")
        let request = try #require(google.requests.first)
        #expect(request.httpMethod == "PATCH")
        #expect(request.url?.path == "/tasks/v1/lists/LIST_A/tasks/open-today")
        #expect(json(request).keys.sorted() == ["status"])
        #expect(json(request)["status"] as? String == "completed")
        #expect(repo.tasks.first { $0.id == "open-today" }?.isCompleted == true)
    }

    @Test func uncompleteSendsNullCompleted() async throws {
        let google = FakeGoogle()
        let repo = try await signedInRepo(google: google)
        try await repo.setCompleted(false, taskID: "done-recent")
        let request = try #require(google.requests.first)
        let body = try #require(String(data: request.httpBody ?? Data(), encoding: .utf8))
        #expect(body.contains(#""completed":null"#))
        #expect(json(request)["status"] as? String == "needsAction")
    }

    @Test func insertSendsPostWithTitleAndDue() async throws {
        let google = FakeGoogle()
        let repo = try await signedInRepo(google: google)
        try await repo.addTask(title: "Buy milk", listID: "LIST_A", due: DateComponents(year: 2026, month: 10, day: 21))
        let request = try #require(google.requests.first)
        #expect(request.httpMethod == "POST")
        #expect(request.url?.path == "/tasks/v1/lists/LIST_A/tasks")
        #expect(json(request)["title"] as? String == "Buy milk")
        #expect(json(request)["due"] as? String == "2026-10-21T00:00:00.000Z")
        #expect(repo.tasks.filter { $0.title == "Buy milk" }.map(\.id) == ["server-1"])
    }

    @Test func createdTaskShowsOnceAfterRefresh() async throws {
        let google = FakeGoogle()
        let repo = try await signedInRepo(google: google)
        try await repo.addTask(title: "Buy milk", listID: "LIST_A", due: nil)
        await repo.refresh()
        #expect(repo.tasks.filter { $0.title == "Buy milk" }.count == 1)
    }

    @Test func failureRollsBack() async throws {
        let google = FakeGoogle()
        let repo = try await signedInRepo(google: google)
        google.override = { $0.httpMethod == "PATCH" || $0.httpMethod == "POST" ? (500, [:], Data()) : nil }
        await #expect(throws: RepositoryError.self) { try await repo.setCompleted(true, taskID: "open-today") }
        #expect(repo.tasks.first { $0.id == "open-today" }?.isCompleted == false)
        let count = repo.tasks.count
        await #expect(throws: RepositoryError.self) { try await repo.addTask(title: "X", listID: "LIST_A", due: nil) }
        #expect(repo.tasks.count == count)
        #expect(!repo.tasks.contains { $0.title == "X" })
    }

    /// Regression (2026-12-02): Google answered "complete task" with HTTP 500 backendError once.
    /// A status PATCH is idempotent, so Dayblink sends it again before it gives up.
    @Test func completeRetriesAfterGoogleServerError() async throws {
        let google = FakeGoogle()
        let repo = try await signedInRepo(google: google)
        let failures = Counter(1)
        google.override = { $0.httpMethod == "PATCH" && failures.take() ? (500, [:], Data()) : nil }
        try await repo.setCompleted(true, taskID: "open-today")
        #expect(google.requests.filter { $0.httpMethod == "PATCH" }.count == 2)
        #expect(repo.tasks.first { $0.id == "open-today" }?.isCompleted == true)
    }

    @Test func completeStopsRetryingAfterThreeAttempts() async throws {
        let google = FakeGoogle()
        let repo = try await signedInRepo(google: google)
        google.override = { $0.httpMethod == "PATCH" ? (500, [:], Data()) : nil }
        await #expect(throws: RepositoryError.self) { try await repo.setCompleted(true, taskID: "open-today") }
        #expect(google.requests.filter { $0.httpMethod == "PATCH" }.count == 3)
    }

    @Test func completeDoesNotRetryClientErrors() async throws {
        let google = FakeGoogle()
        let repo = try await signedInRepo(google: google)
        google.override = { $0.httpMethod == "PATCH" ? (400, [:], Data()) : nil }
        await #expect(throws: RepositoryError.self) { try await repo.setCompleted(true, taskID: "open-today") }
        #expect(google.requests.filter { $0.httpMethod == "PATCH" }.count == 1)
    }

    /// A POST is not idempotent: a retry after a 500 can make a duplicate task.
    @Test func insertIsNotRetried() async throws {
        let google = FakeGoogle()
        let repo = try await signedInRepo(google: google)
        google.override = { $0.httpMethod == "POST" ? (500, [:], Data()) : nil }
        await #expect(throws: RepositoryError.self) { try await repo.addTask(title: "X", listID: "LIST_A", due: nil) }
        #expect(google.requests.filter { $0.httpMethod == "POST" }.count == 1)
    }

    @Test func serverErrorMessageSaysTryAgain() {
        let message = GoogleError.server(status: 500).localizedDescription
        #expect(message == "Google had a temporary problem (HTTP 500). Try again.")
    }

    @Test func offlineSendsNoRequest() async throws {
        let google = FakeGoogle()
        let repo = try await signedInRepo(google: google, online: false)
        await #expect(throws: RepositoryError(message: "Offline – changes are disabled")) {
            try await repo.setCompleted(true, taskID: "open-today")
        }
        await #expect(throws: RepositoryError.self) { try await repo.addTask(title: "X", listID: "LIST_A", due: nil) }
        #expect(google.requests.isEmpty)
        #expect(repo.tasks.first?.isCompleted == false)
    }
}

/// Thread-safe countdown for transport overrides.
final class Counter: @unchecked Sendable {
    private let lock = NSLock()
    private var remaining: Int
    init(_ n: Int) { remaining = n }
    /// Returns true and counts down while the count is above zero.
    func take() -> Bool {
        lock.withLock {
            guard remaining > 0 else { return false }
            remaining -= 1
            return true
        }
    }
}
