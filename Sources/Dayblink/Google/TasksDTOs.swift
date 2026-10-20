import Foundation

struct TaskListsPage: PagedResponse {
    struct List: Decodable, Sendable {
        let id: String
        let title: String?
    }

    let items: [List]?
    let nextPageToken: String?
}

struct TaskDTO: Codable, Sendable {
    let id: String
    let title: String?
    let notes: String?
    let status: String?
    let due: String?
    let completed: String?
    let position: String?
    let parent: String?
    let webViewLink: String?
    let updated: String?
    let deleted: Bool?
    let hidden: Bool?
}

struct TasksPage: PagedResponse {
    let items: [TaskDTO]?
    let nextPageToken: String?
}

/// Body for `tasks.insert`.
struct NewTaskBody: Encodable {
    let title: String
    let due: String?
}

/// Body for `tasks.patch` (complete or uncomplete). `completed: null` must be sent explicitly.
struct TaskStatusPatch: Encodable {
    let status: String

    enum CodingKeys: String, CodingKey { case status, completed }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(status, forKey: .status)
        if status == AgendaTask.Status.needsAction.rawValue {
            try c.encodeNil(forKey: .completed)
        }
    }
}
