import Foundation

struct TasksService: Sendable {
    static let base = "https://tasks.googleapis.com/tasks/v1"
    let client: GoogleAPIClient
    /// Waits before each new attempt of an idempotent write after a Google server error (HTTP 5xx).
    var writeRetryDelays: [Duration] = [.seconds(1), .seconds(3)]

    func taskLists() async throws -> [TaskListSource] {
        let lists = try await client.allPages(TaskListsPage.self) { token in
            GoogleURL.make(Self.base + "/users/@me/lists", query: ["pageToken": token, "maxResults": "100"])
        }
        return lists.map { TaskListSource(id: $0.id, name: $0.title ?? "Tasks", isSelected: true) }
    }

    /// Start of the day 7 days before today. Completed tasks before this are not fetched.
    static func completedMin(today: AgendaDay) -> Date {
        today.adding(days: -7).start
    }

    /// Two queries, because `completedMin` filters by completion time and removes all open tasks:
    /// 1. all open tasks, 2. tasks completed since `completedMin`.
    func tasks(listID: String, completedMin: Date) async throws -> [AgendaTask] {
        async let open = client.allPages(TasksPage.self) { token in
            GoogleURL.make(Self.base + "/lists", [listID, "tasks"], query: [
                "showCompleted": "false",
                "maxResults": "100",
                "pageToken": token,
            ])
        }
        async let done = client.allPages(TasksPage.self) { token in
            GoogleURL.make(Self.base + "/lists", [listID, "tasks"], query: [
                "showCompleted": "true",
                "showHidden": "true",
                "completedMin": GoogleURL.rfc3339(completedMin, timeZone: TimeZone(identifier: "UTC")!),
                "maxResults": "100",
                "pageToken": token,
            ])
        }
        let completed = try await done.filter { $0.status == AgendaTask.Status.completed.rawValue }
        return Self.merge(try await open, completed).compactMap { Self.map($0, listID: listID) }
    }

    /// Merges by id. If a task is in both results, the one with the newer `updated` wins.
    static func merge(_ a: [TaskDTO], _ b: [TaskDTO]) -> [TaskDTO] {
        var byID: [String: TaskDTO] = [:]
        var order: [String] = []
        for task in a + b {
            if let existing = byID[task.id] {
                let old = existing.updated.flatMap(GoogleDateParser.instant) ?? .distantPast
                let new = task.updated.flatMap(GoogleDateParser.instant) ?? .distantPast
                if new > old { byID[task.id] = task }
            } else {
                byID[task.id] = task
                order.append(task.id)
            }
        }
        return order.compactMap { byID[$0] }
    }

    static func map(_ t: TaskDTO, listID: String) -> AgendaTask? {
        guard t.deleted != true else { return nil }
        let title = t.title?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return AgendaTask(
            id: t.id,
            listId: listID,
            title: title.isEmpty ? "(No title)" : title,
            notes: t.notes,
            due: t.due.flatMap(TaskDue.parse),
            status: t.status == AgendaTask.Status.completed.rawValue ? .completed : .needsAction,
            completedAt: t.completed.flatMap(GoogleDateParser.instant),
            position: t.position,
            parentId: t.parent,
            url: t.webViewLink.flatMap(URL.init(string:)),
            updated: t.updated.flatMap(GoogleDateParser.instant)
        )
    }

    // MARK: - Writes (list, insert and patch only; Dayblink never deletes tasks)
    // Only the PATCH is retried. A POST is not idempotent: a retry can make a duplicate task.

    func setCompleted(_ completed: Bool, taskID: String, listID: String) async throws -> AgendaTask {
        let body = TaskStatusPatch(status: completed ? AgendaTask.Status.completed.rawValue : AgendaTask.Status.needsAction.rawValue)
        let url = GoogleURL.make(Self.base + "/lists", [listID, "tasks", taskID])
        // The PATCH sets an absolute status, so it is safe to send again.
        let dto: TaskDTO = try await retryingServerErrors { try await client.send("PATCH", url, body: body) }
        guard let task = Self.map(dto, listID: listID) else { throw GoogleError.decoding("deleted task") }
        return task
    }

    /// Google sometimes answers with HTTP 500 backendError for one request. Use only for idempotent writes.
    private func retryingServerErrors<T>(_ operation: () async throws -> T) async throws -> T {
        for delay in writeRetryDelays {
            do {
                return try await operation()
            } catch GoogleError.server {
                try await Task.sleep(for: delay)
            }
        }
        return try await operation()
    }

    func insert(title: String, listID: String, due: DateComponents?) async throws -> AgendaTask {
        let body = NewTaskBody(title: title, due: due.map(TaskDue.format))
        let url = GoogleURL.make(Self.base + "/lists", [listID, "tasks"])
        let dto: TaskDTO = try await client.send("POST", url, body: body)
        guard let task = Self.map(dto, listID: listID) else { throw GoogleError.decoding("deleted task") }
        return task
    }
}
