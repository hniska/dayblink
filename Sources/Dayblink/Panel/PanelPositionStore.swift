import CoreGraphics
import Foundation

/// Remembers where the user moved the agenda panel: one position for each display.
struct PanelPositionStore {
    let defaults: UserDefaults
    var key = PreferenceKey.panelPositions

    /// Mock data (UI tests) uses its own key, so tests do not move the real panel.
    static var standard: PanelPositionStore {
        let defaults = UserDefaults.standard
        let key = defaults.bool(forKey: "useMockData") ? PreferenceKey.panelPositions + ".mock" : PreferenceKey.panelPositions
        return PanelPositionStore(defaults: defaults, key: key)
    }

    func offset(forScreen id: String) -> CGPoint? {
        guard let xy = all[id], xy.count == 2 else { return nil }
        return CGPoint(x: xy[0], y: xy[1])
    }

    func save(_ offset: CGPoint, forScreen id: String) {
        var positions = all
        positions[id] = [offset.x, offset.y]
        defaults.set(positions, forKey: key)
    }

    func reset() {
        defaults.removeObject(forKey: key)
    }

    private var all: [String: [Double]] {
        defaults.dictionary(forKey: key) as? [String: [Double]] ?? [:]
    }
}
