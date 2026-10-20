import AppKit
import SwiftUI

/// Owns the agenda panel: placement, show/hide, and dismissal rules.
@MainActor
final class PanelController: NSObject, NSWindowDelegate {
    private let panel: AgendaPanel
    private var previousApp: NSRunningApplication?
    /// Called after the panel was hidden.
    var onHide: (() -> Void)?
    /// Called just before the panel is shown.
    var onShow: (() -> Void)?

    var isVisible: Bool { panel.isVisible }

    init<Content: View>(rootView: Content) {
        panel = AgendaPanel(contentRect: NSRect(origin: .zero, size: ScreenPlacement.preferredSize))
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
        panel.onCancel = { [weak self] in self?.hide() }
    }

    /// Routes ⌘-key equivalents from the panel.
    func setKeyEquivalentHandler(_ handler: @escaping (NSEvent) -> Bool) {
        panel.onKeyEquivalent = handler
    }

    func toggle() {
        if panel.isVisible { hide() } else { show() }
    }

    func show() {
        let frontmost = NSWorkspace.shared.frontmostApplication
        if frontmost?.processIdentifier != ProcessInfo.processInfo.processIdentifier {
            previousApp = frontmost
        }
        onShow?()
        let screen = Self.screenWithMouse() ?? NSScreen.main
        if let screen {
            panel.setFrame(ScreenPlacement.frame(screenVisibleFrame: screen.visibleFrame), display: false)
        }
        // No NSApp.activate: a non-activating panel can be key while the other app stays active.
        panel.makeKeyAndOrderFront(nil)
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
        MainActor.assumeIsolated { hide() }
    }

    private static func screenWithMouse() -> NSScreen? {
        let mouse = NSEvent.mouseLocation
        return NSScreen.screens.first { NSMouseInRect(mouse, $0.frame, false) }
    }
}
