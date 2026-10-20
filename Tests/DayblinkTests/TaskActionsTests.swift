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
