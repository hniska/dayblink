import CoreGraphics
import Testing
@testable import Dayblink

struct ScreenPlacementTests {
    @Test func singleDisplayCentersNearTop() {
        let vf = CGRect(x: 0, y: 0, width: 1728, height: 1080)
        let f = ScreenPlacement.frame(screenVisibleFrame: vf)
        #expect(f.size == CGSize(width: 440, height: 600))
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
        #expect(f.height <= 600)
        #expect(f.height == CGFloat(500 - 32))
        #expect(vf.contains(f))
        #expect(f.minY >= vf.minY + ScreenPlacement.margin)
    }

    @Test func heightNeverExceedsMaximum() {
        let vf = CGRect(x: 0, y: 0, width: 3000, height: 2000)
        let f = ScreenPlacement.frame(panelSize: CGSize(width: 440, height: 900), screenVisibleFrame: vf)
        #expect(f.height == 600)
    }
}
