import CoreGraphics
import Foundation
import Testing
@testable import Dayblink

struct ScreenPlacementTests {
    @Test func singleDisplayCentersNearTop() {
        let vf = CGRect(x: 0, y: 0, width: 1728, height: 1080)
        let f = ScreenPlacement.frame(screenVisibleFrame: vf)
        #expect(f.size == CGSize(width: 440, height: 800))
        #expect(f.midX == vf.midX)
        #expect(f.maxY == CGFloat(1080 - 216))
        #expect(vf.contains(f))
    }

    @Test func secondDisplayWithNegativeOrigin() {
        let vf = CGRect(x: -1920, y: -200, width: 1920, height: 1200)
        let f = ScreenPlacement.frame(screenVisibleFrame: vf)
        #expect(f.midX == vf.midX)
        #expect(f.maxY == vf.maxY - CGFloat(240))
        #expect(vf.contains(f))
    }

    @Test func smallDisplayClampsHeight() {
        let vf = CGRect(x: 0, y: 0, width: 800, height: 500)
        let f = ScreenPlacement.frame(screenVisibleFrame: vf)
        #expect(f.height <= 800)
        #expect(f.height == CGFloat(500 - 32))
        #expect(vf.contains(f))
        #expect(f.minY >= vf.minY + ScreenPlacement.margin)
    }

    @Test func heightNeverExceedsMaximum() {
        let vf = CGRect(x: 0, y: 0, width: 3000, height: 2000)
        let f = ScreenPlacement.frame(panelSize: CGSize(width: 440, height: 1000), screenVisibleFrame: vf)
        #expect(f.height == 800)
    }
}

struct MovedPanelPlacementTests {
    let vf = CGRect(x: 0, y: 0, width: 1728, height: 1080)

    @Test func offsetRoundTrips() {
        let moved = CGRect(x: 100, y: 100, width: 440, height: 800)
        let offset = ScreenPlacement.offset(of: moved, in: vf)
        #expect(offset == CGPoint(x: 100, y: 180))
        #expect(ScreenPlacement.frame(savedOffset: offset, screenVisibleFrame: vf) == moved)
    }

    @Test func offsetIsRelativeToTheScreen() {
        let second = CGRect(x: -1920, y: -200, width: 1920, height: 1200)
        let f = ScreenPlacement.frame(savedOffset: CGPoint(x: 50, y: 40), screenVisibleFrame: second)
        #expect(f.minX == -1870)
        #expect(f.maxY == 960)
    }

    @Test func savedOffsetIsClampedOntoTheScreen() {
        let f = ScreenPlacement.frame(savedOffset: CGPoint(x: 1600, y: 900), screenVisibleFrame: vf)
        #expect(vf.contains(f))
        #expect(f.maxX == vf.maxX)
        #expect(f.minY == vf.minY)
        let g = ScreenPlacement.frame(savedOffset: CGPoint(x: -300, y: -50), screenVisibleFrame: vf)
        #expect(vf.contains(g))
        #expect(g.minX == vf.minX)
        #expect(g.maxY == vf.maxY)
    }

    @Test func savedOffsetKeepsClampedSizeOnSmallDisplay() {
        let small = CGRect(x: 0, y: 0, width: 800, height: 500)
        let f = ScreenPlacement.frame(savedOffset: CGPoint(x: 10, y: 10), screenVisibleFrame: small)
        #expect(f.height == CGFloat(500 - 32))
        #expect(small.contains(f))
    }
}

struct PanelPositionStoreTests {
    private func makeStore() -> PanelPositionStore {
        let name = "PanelPositionStoreTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return PanelPositionStore(defaults: defaults)
    }

    @Test func emptyStoreHasNoPosition() {
        #expect(makeStore().offset(forScreen: "A") == nil)
    }

    @Test func remembersOnePositionForEachScreen() {
        let store = makeStore()
        store.save(CGPoint(x: 10, y: 20), forScreen: "A")
        store.save(CGPoint(x: 30, y: 40), forScreen: "B")
        #expect(store.offset(forScreen: "A") == CGPoint(x: 10, y: 20))
        #expect(store.offset(forScreen: "B") == CGPoint(x: 30, y: 40))
        store.save(CGPoint(x: 50, y: 60), forScreen: "A")
        #expect(store.offset(forScreen: "A") == CGPoint(x: 50, y: 60))
    }

    @Test func resetForgetsAllPositions() {
        let store = makeStore()
        store.save(CGPoint(x: 10, y: 20), forScreen: "A")
        store.reset()
        #expect(store.offset(forScreen: "A") == nil)
    }
}
