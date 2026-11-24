import CoreGraphics

/// Pure placement math for the agenda panel, kept free of AppKit so it can be unit tested.
enum ScreenPlacement {
    static let preferredSize = CGSize(width: 440, height: 800)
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

    /// Position of a moved panel: distance from the top-left corner of the visible frame.
    static func offset(of frame: CGRect, in vf: CGRect) -> CGPoint {
        CGPoint(x: frame.minX - vf.minX, y: vf.maxY - frame.maxY)
    }

    /// Frame for a panel that the user moved before. The panel stays fully on the screen.
    static func frame(panelSize: CGSize = preferredSize, savedOffset: CGPoint, screenVisibleFrame vf: CGRect) -> CGRect {
        let size = frame(panelSize: panelSize, screenVisibleFrame: vf).size
        let x = min(max(vf.minX + savedOffset.x, vf.minX), vf.maxX - size.width)
        let top = min(max(vf.maxY - savedOffset.y, vf.minY + size.height), vf.maxY)
        return CGRect(x: x.rounded(), y: (top - size.height).rounded(), width: size.width, height: size.height)
    }
}
