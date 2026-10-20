import AppKit

/// Floating, non-activating panel that can take keyboard focus while another app stays active.
final class AgendaPanel: NSPanel {
    /// Called for Esc when no view in the panel handled it.
    var onCancel: (() -> Void)?
    /// Called for key equivalents (⌘N, ⌘R, ⌘,). Return true if handled.
    var onKeyEquivalent: ((NSEvent) -> Bool)?

    init(contentRect: NSRect) {
        super.init(
            contentRect: contentRect,
            styleMask: [.nonactivatingPanel, .titled, .fullSizeContentView],
            backing: .buffered,
            defer: true
        )
        titleVisibility = .hidden
        titlebarAppearsTransparent = true
        // Moved only from the header (see WindowDragArea), so drags in the list do not move it.
        isMovableByWindowBackground = false
        isMovable = true
        level = .floating
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        animationBehavior = .utilityWindow
        for button in [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton] {
            standardWindowButton(button)?.isHidden = true
        }
        setAccessibilityIdentifier("agendaPanel")
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    override func cancelOperation(_ sender: Any?) {
        onCancel?()
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if onKeyEquivalent?(event) == true { return true }
        return super.performKeyEquivalent(with: event)
    }
}
