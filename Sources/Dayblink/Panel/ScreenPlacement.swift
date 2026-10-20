import CoreGraphics

/// Pure placement math for the agenda panel, kept free of AppKit so it can be unit tested.
enum ScreenPlacement {
    static let preferredSize = CGSize(width: 440, height: 600)
    static let margin: CGFloat = 16
    /// Distance of the panel top below the top of the visible frame, as a fraction of its height.
    static let topOffsetFraction: CGFloat = 0.2

    static func frame(panelSize: CGSize = preferredSize, screenVisibleFrame vf: CGRect) -> CGRect {
        let width = min(panelSize.width, vf.width - 2 * margin)
        let height = min(panelSize.height, preferredSize.height, vf.height - 2 * margin)
        let x = vf.minX + (vf.width - width) / 2
        // AppKit uses a bottom-left origin: the top edge is maxY.
        var top = (vf.maxY - vf.height * topOffsetFraction).rounded()
        let lowestTop = vf.minY + margin + height
        if top < lowestTop { top = lowestTop }
        top = min(top, vf.maxY - margin)
        return CGRect(x: x.rounded(), y: (top - height).rounded(), width: width, height: height)
    }
}
