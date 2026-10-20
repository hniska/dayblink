import Testing
@testable import Dayblink

struct SelectionModelTests {
    let ids: [AgendaItemID] = [.task("a"), .task("b"), .task("c")]

    @Test func moveDownFromNothingSelectsFirst() {
        var s = SelectionModel()
        s.update(items: ids)
        s.moveDown()
        #expect(s.selected == .task("a"))
    }

    @Test func moveUpFromNothingSelectsLast() {
        var s = SelectionModel()
        s.update(items: ids)
        s.moveUp()
        #expect(s.selected == .task("c"))
    }

    @Test func movementClampsAtEdges() {
        var s = SelectionModel()
        s.update(items: ids)
        s.moveDown(); s.moveDown(); s.moveDown(); s.moveDown()
        #expect(s.selected == .task("c"))
        s.moveUp(); s.moveUp(); s.moveUp()
        #expect(s.selected == .task("a"))
    }

    @Test func keepsSelectionWhenItemMoves() {
        var s = SelectionModel()
        s.update(items: ids)
        s.select(.task("b"))
        s.update(items: [.task("c"), .task("b")])
        #expect(s.selected == .task("b"))
    }

    @Test func selectsSameIndexWhenItemDisappears() {
        var s = SelectionModel()
        s.update(items: ids)
        s.select(.task("c"))
        s.update(items: [.task("a"), .task("b")])
        #expect(s.selected == .task("b"))
        s.update(items: [])
        #expect(s.selected == nil)
        s.moveDown()
        #expect(s.selected == nil)
    }
}
