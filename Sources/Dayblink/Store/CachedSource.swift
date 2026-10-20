import Foundation
import SwiftData

@Model
final class CachedSource {
    enum Kind: String, Codable {
        case calendar, taskList
    }

    /// `kind|id`
    @Attribute(.unique) var key: String
    var kind: String
    var sourceId: String
    var name: String
    var color: String?
    var isPrimary: Bool
    var isSelected: Bool
    var order: Int

    init(kind: Kind, id: String, name: String, color: String?, isPrimary: Bool, isSelected: Bool, order: Int) {
        key = Self.key(kind, id)
        self.kind = kind.rawValue
        sourceId = id
        self.name = name
        self.color = color
        self.isPrimary = isPrimary
        self.isSelected = isSelected
        self.order = order
    }

    static func key(_ kind: Kind, _ id: String) -> String { "\(kind.rawValue)|\(id)" }
}
