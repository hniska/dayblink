import AppKit
import OSLog
import SwiftUI

private let log = Logger(subsystem: "se.niska.dayblink", category: "panel")
private let signposter = OSSignposter(subsystem: "se.niska.dayblink", category: .pointsOfInterest)

/// Owns the agenda panel: placement, show/hide, and dismissal rules.
@MainActor
final class PanelController: NSObject, NSWindowDelegate {
    private let panel: AgendaPanel
    private let positions: PanelPositionStore
    private var previousApp: NSRunningApplication?
    /// Last frame set by `show()`. A move to another frame came from the user.
    private var placedFrame: NSRect?
    /// Called after the panel was hidden.
    var onHide: (() -> Void)?
    /// Called just before the panel is shown.
    var onShow: (() -> Void)?

    var isVisible: Bool { panel.isVisible }

    init<Content: View>(rootView: Content, positions: PanelPositionStore = .standard) {
        panel = AgendaPanel(contentRect: NSRect(origin: .zero, size: ScreenPlacement.preferredSize))
        self.positions = positions
        super.init()

        let effect = NSVisualEffectView()
        effect.material = .popover
        effect.blendingMode = .behindWindow
        effect.state = .active
        effect.wantsLayer = true
        effect.layer?.cornerRadius = 12
        effect.layer?.masksToBounds = true

        let hosting = NSHostingView(rootView: rootView)
        hosting.translatesAutoresizingMaskIntoConstraints = false
        effect.addSubview(hosting)
        NSLayoutConstraint.activate([
            hosting.leadingAnchor.constraint(equalTo: effect.leadingAnchor),
            hosting.trailingAnchor.constraint(equalTo: effect.trailingAnchor),
            hosting.topAnchor.constraint(equalTo: effect.topAnchor),
            hosting.bottomAnchor.constraint(equalTo: effect.bottomAnchor),
        ])
        panel.contentView = effect
        panel.delegate = self
        panel.onCancel = { [weak self] in
            guard let self else { return }
            if self.onCancel?() != true { self.hide() }
        }
    }

    /// Called for Esc. Return true if the content handled it (the panel then stays open).
    var onCancel: (() -> Bool)?

    /// Routes ⌘-key equivalents from the panel.
    func setKeyEquivalentHandler(_ handler: @escaping (NSEvent) -> Bool) {
        panel.onKeyEquivalent = handler
    }

    func toggle() {
        if panel.isVisible { hide() } else { show() }
    }

    func show() {
        // Shortcut → first frame. Target: < 150 ms with warm data (see Instruments, Points of Interest).
        let interval = signposter.beginInterval("ShowPanel")
        let frontmost = NSWorkspace.shared.frontmostApplication
        if frontmost?.processIdentifier != ProcessInfo.processInfo.processIdentifier {
            previousApp = frontmost
        }
        onShow?()
        let screen = Self.screenWithMouse() ?? NSScreen.main
        if let screen {
            let frame = Self.frame(on: screen, positions: positions)
            placedFrame = frame
            panel.setFrame(frame, display: false)
        }
        // No NSApp.activate: a non-activating panel can be key while the other app stays active.
        panel.makeKeyAndOrderFront(nil)
        DispatchQueue.main.async { signposter.endInterval("ShowPanel", interval) }
        log.debug("show; frontmost=\(frontmost?.bundleIdentifier ?? "-", privacy: .public) isKey=\(self.panel.isKeyWindow)")
    }

    func hide() {
        guard panel.isVisible else { return }
        panel.orderOut(nil)
        // Only needed if Dayblink became active (for example after a click in a text field).
        if NSApp.isActive, let previousApp, !previousApp.isTerminated {
            previousApp.activate()
        }
        onHide?()
    }

    /// Hides the panel without giving focus back, for example before Settings opens.
    func hideForAppWindow() {
        guard panel.isVisible else { return }
        panel.orderOut(nil)
        onHide?()
    }

    nonisolated func windowDidResignKey(_ notification: Notification) {
        MainActor.assumeIsolated {
            let front = NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? "-"
            log.debug("resign key; frontmost=\(front, privacy: .public)")
            hide()
        }
    }

    nonisolated func windowDidMove(_ notification: Notification) {
        MainActor.assumeIsolated {
            guard panel.isVisible, panel.frame != placedFrame, let screen = panel.screen else { return }
            let offset = ScreenPlacement.offset(of: panel.frame, in: screen.visibleFrame)
            positions.save(offset, forScreen: screen.positionID)
            log.debug("moved; offset=\(offset.x),\(offset.y)")
        }
    }

    private static func frame(on screen: NSScreen, positions: PanelPositionStore) -> NSRect {
        let vf = screen.visibleFrame
        if let offset = positions.offset(forScreen: screen.positionID) {
            return ScreenPlacement.frame(savedOffset: offset, screenVisibleFrame: vf)
        }
        return ScreenPlacement.frame(screenVisibleFrame: vf)
    }

    private static func screenWithMouse() -> NSScreen? {
        let mouse = NSEvent.mouseLocation
        return NSScreen.screens.first { NSMouseInRect(mouse, $0.frame, false) }
    }
}

private extension NSScreen {
    /// Stable display ID for saved panel positions.
    var positionID: String {
        let number = deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber
        if let number, let uuid = CGDisplayCreateUUIDFromDisplayID(number.uint32Value)?.takeRetainedValue() {
            return CFUUIDCreateString(nil, uuid) as String
        }
        return localizedName
    }
}
