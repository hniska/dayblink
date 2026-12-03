import Foundation
import Testing
@testable import Dayblink

final class SleepRecorder: @unchecked Sendable {
    private let lock = NSLock()
    private var _delays: [TimeInterval] = []
    var delays: [TimeInterval] { lock.withLock { _delays } }
    func record(_ d: TimeInterval) { lock.withLock { _delays.append(d) } }
}

struct SyncCoordinatorTests {
    let google = FakeGoogle()
    let sleeps = SleepRecorder()
    let now = date("2026-10-20T08:00:00Z")
    let sthlm = calendar("Europe/Stockholm")

    func make(auth: any GoogleAuthProviding = FakeAuth(tokens: ["t"]), online: Bool = true) throws -> (SyncCoordinator, LocalStore) {
        let store = try LocalStore.make(inMemory: true)
        let client = GoogleAPIClient(auth: auth, transport: google)
        let recorder = sleeps
        let backoff = Backoff(jitter: { 1 }, sleep: { recorder.record($0) })
        let now = self.now
        let cal = sthlm
        let coordinator = SyncCoordinator(
            calendarService: CalendarService(client: client),
            tasksService: TasksService(client: client),
            store: store,
            isOnline: { online },
            clock: { now },
            calendar: { cal },
            backoff: backoff
        )
        return (coordinator, store)
    }

    @Test func fullRefreshFillsCache() async throws {
        let (sync, store) = try make()
        #expect(await sync.refresh(selectedDay: nil) == .success)
        let data = try await store.load()
        #expect(data.calendars.count == 3)
        #expect(data.taskLists.count == 2)
        // Only the primary calendar is selected at first sign-in.
        #expect(Set(data.events.map(\.calendarId)) == ["me@example.com"])
        #expect(data.events.count == 5)
        #expect(Set(data.tasks.map(\.id)) == ["open-today", "open-undated", "open-ancient", "done-recent"])
        #expect(google.requests(pathContaining: "/events").count == 2) // one calendar, two pages
    }

    @Test func secondRefreshMakesNoDuplicates() async throws {
        let (sync, store) = try make()
        _ = await sync.refresh(selectedDay: nil)
        _ = await sync.refresh(selectedDay: nil)
        let data = try await store.load()
        #expect(data.events.count == 5)
        #expect(data.tasks.count == 4)
    }

    @Test func pageTwoFailureLeavesCacheUnchanged() async throws {
        let (sync, store) = try make()
        _ = await sync.refresh(selectedDay: nil)
        let before = try await store.load()
        google.override = { request in
            FakeGoogle.query(request)["pageToken"] == "EV_PAGE_2" ? (500, [:], Data()) : nil
        }
        let outcome = await sync.refresh(selectedDay: nil)
        guard case .failed = outcome else {
            Issue.record("Expected failure, got \(outcome)")
            return
        }
        let after = try await store.load()
        #expect(after.events == before.events)
        #expect(after.tasks == before.tasks)
    }

    @Test func rateLimitWithRetryAfterIsRetried() async throws {
        let (sync, _) = try make()
        nonisolated(unsafe) var failures = 1
        let lock = NSLock()
        google.override = { request in
            lock.withLock {
                guard request.url!.path.hasSuffix("/users/@me/lists"), failures > 0 else { return nil }
                failures -= 1
                return (429, ["Retry-After": "3"], Data())
            }
        }
        #expect(await sync.refresh(selectedDay: nil) == .success)
        #expect(sleeps.delays == [3])
        #expect(google.requests(pathContaining: "/users/@me/lists").count == 2)
    }

    @Test func serverErrorsBackOffExponentiallyThenFail() async throws {
        let (sync, _) = try make()
        google.override = { request in
            request.url!.path.hasSuffix("/users/@me/lists") ? (503, [:], Data()) : nil
        }
        guard case .failed = await sync.refresh(selectedDay: nil) else {
            Issue.record("Expected failure")
            return
        }
        #expect(sleeps.delays == [2, 4, 8])
    }

    @Test func offlineKeepsCache() async throws {
        let (sync, store) = try make()
        _ = await sync.refresh(selectedDay: nil)
        let before = try await store.load()
        google.offline = true
        #expect(await sync.refresh(selectedDay: nil) == .offline)
        #expect(try await store.load().events == before.events)
        let (offlineSync, _) = try make(online: false)
        google.reset()
        #expect(await offlineSync.refresh(selectedDay: nil) == .offline)
        #expect(google.requests.isEmpty)
    }

    @Test func expiredAuthReportsSignedOut() async throws {
        let (sync, _) = try make(auth: ExpiredAuth())
        #expect(await sync.refresh(selectedDay: nil) == .signedOut)
    }

    @Test func ensureLoadedFetchesOnlyMissingWindow() async throws {
        let (sync, _) = try make()
        _ = await sync.refresh(selectedDay: nil)
        google.reset()
        let today = AgendaDay.today(calendar: sthlm, now: now)
        #expect(await sync.ensureLoaded(day: today.adding(days: 3)) == .unchanged)
        #expect(google.requests.isEmpty)

        #expect(await sync.ensureLoaded(day: today.adding(days: 20)) == .success)
        let first = try #require(google.requests(pathContaining: "/events").first)
        let window = CalendarService.window(around: today.adding(days: 20))
        #expect(FakeGoogle.query(first)["timeMin"] == GoogleURL.rfc3339(window.start, timeZone: sthlm.timeZone))
        #expect(google.requests(pathContaining: "/events").count == 2) // two pages, one request window

        google.reset()
        #expect(await sync.ensureLoaded(day: today.adding(days: 22)) == .unchanged)
        #expect(google.requests.isEmpty)
    }
}

struct ExpiredAuth: GoogleAuthProviding {
    var state: AccountStatus { .signedOut(.expired) }
    func signIn() async throws {}
    func signOut() async throws {}
    func validAccessToken(forceRefresh: Bool) async throws -> String { throw AuthError.expired }
}
