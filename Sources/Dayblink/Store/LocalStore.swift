import Foundation
import SwiftData

struct CachedData: Sendable, Equatable {
    var events: [AgendaEvent] = []
    var tasks: [AgendaTask] = []
    var calendars: [CalendarSource] = []
    var taskLists: [TaskListSource] = []
    var lastSuccess: Date?
}

/// The only code that writes SwiftData. All writes go through this actor one by one.
@ModelActor
actor LocalStore {
    static let schema = Schema([
        CachedEvent.self, CachedTask.self, CachedSource.self, SyncStateRecord.self, PendingTaskChange.self,
    ])

    static func makeContainer(inMemory: Bool = false) throws -> ModelContainer {
        if inMemory {
            return try ModelContainer(for: schema, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        }
        let dir = URL.applicationSupportDirectory.appending(path: "se.niska.dayblink", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(
            at: dir, withIntermediateDirectories: true,
            attributes: [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication]
        )
        let config = ModelConfiguration(schema: schema, url: dir.appending(path: "Dayblink.store"))
        return try ModelContainer(for: schema, configurations: config)
    }

    static func make(inMemory: Bool = false) throws -> LocalStore {
        LocalStore(modelContainer: try makeContainer(inMemory: inMemory))
    }

    // MARK: - Read

    /// Cached data for the selected sources. Sources that were never synced show everything.
    func load() throws -> CachedData {
        let sources = try modelContext.fetch(FetchDescriptor<CachedSource>(sortBy: [SortDescriptor(\.order)]))
        let calendars = sources.filter { $0.kind == CachedSource.Kind.calendar.rawValue }.map {
            CalendarSource(id: $0.sourceId, name: $0.name, color: $0.color, isPrimary: $0.isPrimary, isSelected: $0.isSelected)
        }
        let lists = sources.filter { $0.kind == CachedSource.Kind.taskList.rawValue }.map {
            TaskListSource(id: $0.sourceId, name: $0.name, isSelected: $0.isSelected)
        }
        let selectedCalendars = Set(calendars.filter(\.isSelected).map(\.id))
        let selectedLists = Set(lists.filter(\.isSelected).map(\.id))
        let events = try modelContext.fetch(FetchDescriptor<CachedEvent>())
            .filter { calendars.isEmpty || selectedCalendars.contains($0.calendarId) }
            .map(\.agendaEvent)
        let tasks = try modelContext.fetch(FetchDescriptor<CachedTask>())
            .filter { lists.isEmpty || selectedLists.contains($0.listId) }
            .map(\.agendaTask)
        let lastSuccess = try modelContext.fetch(FetchDescriptor<SyncStateRecord>())
            .compactMap(\.lastSuccess).max()
        return CachedData(events: events, tasks: tasks, calendars: calendars, taskLists: lists, lastSuccess: lastSuccess)
    }

    func selectedSources() throws -> (calendars: [CalendarSource], taskLists: [TaskListSource]) {
        let sources = try modelContext.fetch(FetchDescriptor<CachedSource>(
            predicate: #Predicate { $0.isSelected },
            sortBy: [SortDescriptor(\.order)]
        ))
        return (
            sources.filter { $0.kind == CachedSource.Kind.calendar.rawValue }.map {
                CalendarSource(id: $0.sourceId, name: $0.name, color: $0.color, isPrimary: $0.isPrimary, isSelected: true)
            },
            sources.filter { $0.kind == CachedSource.Kind.taskList.rawValue }.map {
                TaskListSource(id: $0.sourceId, name: $0.name, isSelected: true)
            }
        )
    }

    func coverage(calendarID: String) throws -> DateInterval? {
        guard let r = try record("events|\(calendarID)"), let from = r.coveredFrom, let to = r.coveredTo else { return nil }
        return DateInterval(start: from, end: to)
    }

    func pendingTaskIDs() throws -> Set<String> {
        Set(try modelContext.fetch(FetchDescriptor<PendingTaskChange>()).map(\.taskId))
    }

    // MARK: - Refresh results

    /// In one save: delete cached events of the calendar in the window, then insert the fetched events.
    func replaceEvents(calendarID: String, window: DateInterval, events: [AgendaEvent], now: Date) throws {
        let start = window.start
        let end = window.end
        let old = try modelContext.fetch(FetchDescriptor<CachedEvent>(predicate: #Predicate {
            $0.calendarId == calendarID && $0.start < end && $0.end > start
        }))
        old.forEach(modelContext.delete)
        // Events that start before the window can already exist (multi-day): replace by key.
        let keys = Set(events.map { CachedEvent.key(calendarId: $0.calendarId, eventId: $0.id) })
        let existing = try modelContext.fetch(FetchDescriptor<CachedEvent>(predicate: #Predicate { $0.calendarId == calendarID }))
        existing.filter { keys.contains($0.key) }.forEach(modelContext.delete)
        var seen = Set<String>()
        for event in events where seen.insert(CachedEvent.key(calendarId: event.calendarId, eventId: event.id)).inserted {
            modelContext.insert(CachedEvent(event, cachedAt: now))
        }
        let r = try recordOrNew("events|\(calendarID)")
        let covered = Self.union(r, window)
        r.coveredFrom = covered.start
        r.coveredTo = covered.end
        r.lastSuccess = now
        r.lastAttempt = now
        r.lastError = nil
        try modelContext.save()
    }

    /// The covered range after a fetch: the union if the ranges touch, otherwise only the new window.
    private static func union(_ r: SyncStateRecord, _ window: DateInterval) -> DateInterval {
        guard let from = r.coveredFrom, let to = r.coveredTo, from <= window.end, to >= window.start else { return window }
        return DateInterval(start: min(from, window.start), end: max(to, window.end))
    }

    /// In one save: upsert by id and delete ids that are not in the response.
    /// Tasks with a pending change are not touched.
    func replaceTasks(listID: String, tasks: [AgendaTask], now: Date) throws {
        let pending = try pendingTaskIDs()
        let cached = try modelContext.fetch(FetchDescriptor<CachedTask>(predicate: #Predicate { $0.listId == listID }))
        var byID = Dictionary(cached.map { ($0.taskId, $0) }, uniquingKeysWith: { a, _ in a })
        let incoming = Set(tasks.map(\.id))
        for (id, row) in byID where !incoming.contains(id) && !pending.contains(id) {
            modelContext.delete(row)
            byID[id] = nil
        }
        for task in tasks where !pending.contains(task.id) {
            if let row = byID[task.id] {
                row.apply(task)
            } else if let other = try row(taskID: task.id) {
                other.apply(task) // moved between lists
            } else {
                modelContext.insert(CachedTask(task))
            }
        }
        let r = try recordOrNew("tasks|\(listID)")
        r.lastSuccess = now
        r.lastAttempt = now
        r.lastError = nil
        try modelContext.save()
    }

    /// Saves the source lists. Keeps the user's selection. New sources: primary calendar and all task lists.
    func updateSources(calendars: [CalendarSource]?, taskLists: [TaskListSource]?) throws {
        if let calendars { try update(kind: .calendar, calendars.map { ($0.id, $0.name, $0.color, $0.isPrimary, $0.isPrimary) }) }
        if let taskLists { try update(kind: .taskList, taskLists.map { ($0.id, $0.name, nil, false, true) }) }
        try modelContext.save()
    }

    private func update(kind: CachedSource.Kind, _ items: [(String, String, String?, Bool, Bool)]) throws {
        let kindRaw = kind.rawValue
        let existing = try modelContext.fetch(FetchDescriptor<CachedSource>(predicate: #Predicate { $0.kind == kindRaw }))
        var byID = Dictionary(existing.map { ($0.sourceId, $0) }, uniquingKeysWith: { a, _ in a })
        let ids = Set(items.map(\.0))
        for (id, row) in byID where !ids.contains(id) {
            modelContext.delete(row)
            byID[id] = nil
            try deleteCachedData(kind: kind, id: id)
        }
        for (order, (id, name, color, primary, defaultSelected)) in items.enumerated() {
            if let row = byID[id] {
                row.name = name
                row.color = color
                row.isPrimary = primary
                row.order = order
            } else {
                modelContext.insert(CachedSource(
                    kind: kind, id: id, name: name, color: color, isPrimary: primary,
                    isSelected: defaultSelected, order: order
                ))
            }
        }
    }

    private func deleteCachedData(kind: CachedSource.Kind, id: String) throws {
        switch kind {
        case .calendar:
            try modelContext.delete(model: CachedEvent.self, where: #Predicate { $0.calendarId == id })
            if let r = try record("events|\(id)") { modelContext.delete(r) }
        case .taskList:
            try modelContext.delete(model: CachedTask.self, where: #Predicate { $0.listId == id })
            if let r = try record("tasks|\(id)") { modelContext.delete(r) }
        }
    }

    func setSelected(_ kind: CachedSource.Kind, id: String, selected: Bool) throws {
        let key = CachedSource.key(kind, id)
        guard let row = try modelContext.fetch(FetchDescriptor<CachedSource>(predicate: #Predicate { $0.key == key })).first else { return }
        row.isSelected = selected
        try modelContext.save()
    }

    func recordFailure(_ resourceID: String, error: String, now: Date) throws {
        let r = try recordOrNew(resourceID)
        r.lastAttempt = now
        r.lastError = error
        try modelContext.save()
    }

    func recordSuccess(_ resourceID: String, now: Date) throws {
        let r = try recordOrNew(resourceID)
        r.lastAttempt = now
        r.lastSuccess = now
        r.lastError = nil
        try modelContext.save()
    }

    // MARK: - Pending task changes

    /// Applies an optimistic change and records it. Returns the change id.
    func beginChange(_ kind: PendingTaskChange.Kind, task: AgendaTask, now: Date) throws -> UUID {
        let row = try row(taskID: task.id)
        let original = try row.map { try JSONEncoder().encode($0.agendaTask) }
        var optimistic = task
        switch kind {
        case .complete:
            optimistic.status = .completed
            optimistic.completedAt = now
        case .uncomplete:
            optimistic.status = .needsAction
            optimistic.completedAt = nil
        case .insert:
            break
        }
        if let row { row.apply(optimistic) } else { modelContext.insert(CachedTask(optimistic)) }
        let change = PendingTaskChange(taskId: task.id, kind: kind, original: original, startedAt: now)
        modelContext.insert(change)
        try modelContext.save()
        return change.changeId
    }

    /// Success: writes the server task (replaces a temporary id) and removes the pending change.
    func finishChange(_ changeID: UUID, serverTask: AgendaTask) throws {
        guard let change = try change(changeID) else { return }
        if change.taskId != serverTask.id, let temp = try row(taskID: change.taskId) {
            modelContext.delete(temp)
        }
        if let row = try row(taskID: serverTask.id) { row.apply(serverTask) } else { modelContext.insert(CachedTask(serverTask)) }
        modelContext.delete(change)
        try modelContext.save()
    }

    /// Failure: restores the original task (or deletes an inserted one) and removes the pending change.
    func rollbackChange(_ changeID: UUID) throws {
        guard let change = try change(changeID) else { return }
        let row = try row(taskID: change.taskId)
        if let data = change.original, let original = try? JSONDecoder().decode(AgendaTask.self, from: data) {
            row?.apply(original)
        } else if let row {
            modelContext.delete(row)
        }
        modelContext.delete(change)
        try modelContext.save()
    }

    // MARK: - Delete

    func deleteAll() throws {
        try modelContext.delete(model: CachedEvent.self)
        try modelContext.delete(model: CachedTask.self)
        try modelContext.delete(model: CachedSource.self)
        try modelContext.delete(model: SyncStateRecord.self)
        try modelContext.delete(model: PendingTaskChange.self)
        try modelContext.save()
    }

    // MARK: - Helpers

    private func row(taskID: String) throws -> CachedTask? {
        try modelContext.fetch(FetchDescriptor<CachedTask>(predicate: #Predicate { $0.taskId == taskID })).first
    }

    private func change(_ id: UUID) throws -> PendingTaskChange? {
        try modelContext.fetch(FetchDescriptor<PendingTaskChange>(predicate: #Predicate { $0.changeId == id })).first
    }

    private func record(_ id: String) throws -> SyncStateRecord? {
        try modelContext.fetch(FetchDescriptor<SyncStateRecord>(predicate: #Predicate { $0.resourceId == id })).first
    }

    private func recordOrNew(_ id: String) throws -> SyncStateRecord {
        if let r = try record(id) { return r }
        let r = SyncStateRecord(resourceId: id)
        modelContext.insert(r)
        return r
    }
}
