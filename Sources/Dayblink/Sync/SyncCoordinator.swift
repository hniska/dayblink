import Foundation
import OSLog

private let log = Logger(subsystem: "se.niska.dayblink", category: "sync")

enum SyncOutcome: Equatable, Sendable {
    case success
    case offline
    case signedOut
    case failed(String)
    /// Nothing to do (for example, the day is already cached).
    case unchanged
}

/// Fetches from Google and writes to `LocalStore`. Each source is all-or-nothing.
actor SyncCoordinator {
    static let maxConcurrent = 4

    private let calendarService: CalendarService
    private let tasksService: TasksService
    private let store: LocalStore
    private let isOnline: @Sendable () -> Bool
    private let clock: @Sendable () -> Date
    private let calendar: @Sendable () -> Calendar
    private let backoff: Backoff

    init(
        calendarService: CalendarService,
        tasksService: TasksService,
        store: LocalStore,
        isOnline: @escaping @Sendable () -> Bool = { true },
        clock: @escaping @Sendable () -> Date = Date.init,
        calendar: @escaping @Sendable () -> Calendar = { .current },
        backoff: Backoff = Backoff()
    ) {
        self.calendarService = calendarService
        self.tasksService = tasksService
        self.store = store
        self.isOnline = isOnline
        self.clock = clock
        self.calendar = calendar
        self.backoff = backoff
    }

    private enum Job: Sendable {
        case events(CalendarSource, DateInterval)
        case tasks(TaskListSource)

        var resourceID: String {
            switch self {
            case let .events(c, _): "events|\(c.id)"
            case let .tasks(l): "tasks|\(l.id)"
            }
        }

        /// Job type without IDs, for public log text.
        var kind: String {
            switch self {
            case .events: "events"
            case .tasks: "tasks"
            }
        }
    }

    /// Full refresh: source lists, then events (window around today and the selected day) and tasks.
    func refresh(selectedDay: AgendaDay?) async -> SyncOutcome {
        guard isOnline() else {
            log.info("Refresh skipped: offline")
            return .offline
        }
        let now = clock()
        let today = AgendaDay.today(calendar: calendar(), now: now)
        log.info("Refresh started")
        do {
            async let calendars = backoff.run { try await self.calendarService.calendars() }
            async let lists = backoff.run { try await self.tasksService.taskLists() }
            let (c, l) = try await (calendars, lists)
            try await store.updateSources(calendars: c, taskLists: l)
            try await store.recordSuccess("sources", now: now)
            log.debug("Sources: \(c.count) calendars, \(l.count) task lists")
        } catch {
            log.error("Could not load the calendar and task lists: \(error.localizedDescription, privacy: .public)")
            return outcome(for: [error])
        }

        let selected: (calendars: [CalendarSource], taskLists: [TaskListSource])
        do { selected = try await store.selectedSources() } catch { return .failed(error.localizedDescription) }

        var windows = [CalendarService.window(around: today)]
        if let selectedDay, !windows[0].contains(selectedDay.start) {
            windows.append(CalendarService.window(around: selectedDay))
        }
        let jobs = selected.calendars.flatMap { c in windows.map { Job.events(c, $0) } }
            + selected.taskLists.map { Job.tasks($0) }
        return await run(jobs, now: now, today: today)
    }

    /// Fetches events for calendars whose cached range does not contain the day.
    func ensureLoaded(day: AgendaDay) async -> SyncOutcome {
        let selected: [CalendarSource]
        do { selected = try await store.selectedSources().calendars } catch { return .failed(error.localizedDescription) }
        var missing: [CalendarSource] = []
        for c in selected {
            let covered = try? await store.coverage(calendarID: c.id)
            if covered.map({ $0.start <= day.start && day.end <= $0.end }) != true { missing.append(c) }
        }
        guard !missing.isEmpty else { return .unchanged }
        guard isOnline() else { return .offline }
        log.info("Loading events of \(missing.count) calendars for a day outside the cache")
        let window = CalendarService.window(around: day)
        let now = clock()
        return await run(missing.map { .events($0, window) }, now: now, today: AgendaDay.today(calendar: calendar(), now: now))
    }

    private func run(_ jobs: [Job], now: Date, today: AgendaDay) async -> SyncOutcome {
        let started = Date()
        let errors = await withTaskGroup(of: Error?.self) { group in
            var pending = jobs[...]
            var errors: [Error] = []
            func addNext() {
                guard let job = pending.popFirst() else { return }
                group.addTask { await self.perform(job, now: now, today: today) }
            }
            for _ in 0..<Self.maxConcurrent { addNext() }
            for await error in group {
                if let error { errors.append(error) }
                addNext()
            }
            return errors
        }
        if Task.isCancelled {
            log.info("Sync cancelled")
            return .unchanged
        }
        let result = errors.isEmpty ? SyncOutcome.success : outcome(for: errors)
        let ms = Int(Date().timeIntervalSince(started) * 1000)
        log.info("Sync finished: \(jobs.count) jobs, \(errors.count) failed, \(ms) ms, outcome \(String(describing: result), privacy: .public)")
        return result
    }

    private func perform(_ job: Job, now: Date, today: AgendaDay) async -> Error? {
        do {
            switch job {
            case let .events(source, window):
                let tz = calendar().timeZone
                let events = try await backoff.run {
                    try await self.calendarService.events(calendar: source, window: window, timeZone: tz)
                }
                try Task.checkCancellation()
                try await store.replaceEvents(calendarID: source.id, window: window, events: events, now: now)
                log.debug("Synced \(events.count) events of one calendar")
            case let .tasks(list):
                let min = TasksService.completedMin(today: today)
                let tasks = try await backoff.run { try await self.tasksService.tasks(listID: list.id, completedMin: min) }
                try Task.checkCancellation()
                try await store.replaceTasks(listID: list.id, tasks: tasks, now: now)
                log.debug("Synced \(tasks.count) tasks of one task list")
            }
            return nil
        } catch is CancellationError {
            return nil
        } catch {
            log.error("Sync of \(job.kind, privacy: .public) (\(job.resourceID, privacy: .private)) failed: \(error.localizedDescription, privacy: .public)")
            try? await store.recordFailure(job.resourceID, error: error.localizedDescription, now: now)
            return error
        }
    }

    private func outcome(for errors: [Error]) -> SyncOutcome {
        if errors.contains(where: { ($0 as? AuthError) == .expired || ($0 as? AuthError) == .notSignedIn || ($0 as? GoogleError) == .unauthorized }) {
            return .signedOut
        }
        if errors.contains(where: { ($0 as? GoogleError) == .offline }) { return .offline }
        return .failed(errors.first?.localizedDescription ?? "Sync failed.")
    }
}
