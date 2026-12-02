import Foundation
import Testing
@testable import Dayblink

@MainActor
struct LiveAgendaRepositoryTests {
    let now = date("2026-10-20T08:00:00Z")

    static func make(
        google: FakeGoogle,
        store: LocalStore,
        authStore: InMemoryAuthStateStore,
        online: Bool = true,
        now: Date
    ) throws -> (LiveAgendaRepository, GoogleAuthService) {
        let auth = GoogleAuthService(config: AuthFixtures.config, store: authStore)
        let client = GoogleAPIClient(auth: auth, transport: google)
        let calendarService = CalendarService(client: client)
        let tasksService = TasksService(client: client, writeRetryDelays: [.zero, .zero])
        let cal = calendar("Europe/Stockholm")
        let coordinator = SyncCoordinator(
            calendarService: calendarService, tasksService: tasksService, store: store,
            isOnline: { online }, clock: { now }, calendar: { cal },
            backoff: Backoff(jitter: { 1 }, sleep: { _ in })
        )
        let repo = LiveAgendaRepository(
            auth: auth, store: store, coordinator: coordinator, tasksService: tasksService,
            isOnline: { online }, clock: { now }
        )
        return (repo, auth)
    }

    @Test func launchShowsCacheWhenNetworkAlwaysFails() async throws {
        let store = try LocalStore.make(inMemory: true)
        try await store.updateSources(
            calendars: [CalendarSource(id: "C1", name: "Work", color: nil, isPrimary: true, isSelected: true)],
            taskLists: [TaskListSource(id: "L1", name: "Tasks", isSelected: true)]
        )
        try await store.replaceEvents(
            calendarID: "C1", window: DateInterval(start: date("2026-10-17T00:00:00Z"), end: date("2026-10-28T00:00:00Z")),
            events: [makeEvent("e1", "2026-10-20T09:00:00Z", "2026-10-20T10:00:00Z", calendar: "C1")], now: now
        )
        try await store.replaceTasks(listID: "L1", tasks: [makeTask("t1", due: "2026-10-20T00:00:00.000Z", list: "L1")], now: now)

        let google = FakeGoogle()
        google.override = { _ in (500, [:], Data()) }
        let authStore = InMemoryAuthStateStore()
        try authStore.save(AuthFixtures.authState())
        let (repo, _) = try Self.make(google: google, store: store, authStore: authStore, now: now)

        await repo.reload()
        #expect(repo.hasLoaded)
        #expect(repo.events.map(\.id) == ["e1"])
        #expect(repo.tasks.map(\.id) == ["t1"])
        #expect(google.requests.isEmpty, "The cache must show before any network call")

        await repo.refresh()
        #expect(repo.events.map(\.id) == ["e1"])
        guard case .failed = repo.syncStatus else {
            Issue.record("Expected failed status, got \(repo.syncStatus)")
            return
        }
    }

    @Test func offlineKeepsCacheAndShowsOffline() async throws {
        let store = try LocalStore.make(inMemory: true)
        try await store.replaceTasks(listID: "L1", tasks: [makeTask("t1", list: "L1")], now: now)
        let authStore = InMemoryAuthStateStore()
        try authStore.save(AuthFixtures.authState())
        let google = FakeGoogle()
        let (repo, _) = try Self.make(google: google, store: store, authStore: authStore, online: false, now: now)
        await repo.reload()
        await repo.refresh()
        #expect(repo.syncStatus.isOffline)
        #expect(repo.tasks.count == 1)
        #expect(google.requests.isEmpty)
    }

    @Test func signedOutWithoutCacheIsLoadedAndShowsSignedOut() async throws {
        let store = try LocalStore.make(inMemory: true)
        let (repo, _) = try Self.make(google: FakeGoogle(), store: store, authStore: InMemoryAuthStateStore(), now: now)
        await repo.reload()
        #expect(repo.hasLoaded)
        #expect(repo.account == .signedOut(.never))
    }

    @Test func firstRefreshFillsRepository() async throws {
        let store = try LocalStore.make(inMemory: true)
        let authStore = InMemoryAuthStateStore()
        try authStore.save(AuthFixtures.authState())
        let (repo, _) = try Self.make(google: FakeGoogle(), store: store, authStore: authStore, now: now)
        await repo.reload()
        #expect(!repo.hasLoaded, "First launch without cache shows the loading state")
        await repo.refresh()
        #expect(repo.hasLoaded)
        #expect(repo.events.count == 5)
        #expect(repo.calendars.count == 3)
        #expect(repo.syncStatus == .idle(lastSuccess: now))
    }
}
