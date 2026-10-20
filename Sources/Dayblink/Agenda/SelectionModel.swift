import Foundation

/// Keyboard selection over the agenda items, across all sections.
struct SelectionModel: Equatable {
    private(set) var items: [AgendaItemID] = []
    private(set) var selected: AgendaItemID?

    /// Replaces the items. Keeps the selection if the item still exists, otherwise selects the item at the same index.
    mutating func update(items newItems: [AgendaItemID]) {
        let oldIndex = selected.flatMap { items.firstIndex(of: $0) }
        items = newItems
        if let selected, newItems.contains(selected) { return }
        if newItems.isEmpty {
            selected = nil
        } else if let oldIndex {
            selected = newItems[min(oldIndex, newItems.count - 1)]
        } else {
            selected = nil
        }
    }

    mutating func moveDown() {
        guard !items.isEmpty else { return }
        guard let selected, let i = items.firstIndex(of: selected) else {
            self.selected = items.first
            return
        }
        self.selected = items[min(i + 1, items.count - 1)]
    }

    mutating func moveUp() {
        guard !items.isEmpty else { return }
        guard let selected, let i = items.firstIndex(of: selected) else {
            self.selected = items.last
            return
        }
        self.selected = items[max(i - 1, 0)]
    }

    mutating func select(_ id: AgendaItemID?) {
        selected = id.flatMap { items.contains($0) ? $0 : nil }
    }

    mutating func clear() { selected = nil }
}
