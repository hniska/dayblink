import AppKit
import KeyboardShortcuts
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private(set) var panelController: PanelController!
    private let settingsWindow = SettingsWindowController()

    func applicationDidFinishLaunching(_ notification: Notification) {
        panelController = PanelController(rootView: FocusSpikeView())
        panelController.setKeyEquivalentHandler { [weak self] event in
            self?.handleKeyEquivalent(event) ?? false
        }
        KeyboardShortcuts.onKeyUp(for: .togglePanel) { [weak self] in
            self?.panelController.toggle()
        }
        if UserDefaults.standard.bool(forKey: "openPanelOnLaunch") {
            panelController.show()
        }
    }

    func showPanel() {
        panelController.show()
    }

    func openSettings() {
        panelController.hideForAppWindow()
        settingsWindow.show()
    }

    private func handleKeyEquivalent(_ event: NSEvent) -> Bool {
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        guard flags == .command else { return false }
        switch event.charactersIgnoringModifiers {
        case ",":
            openSettings()
            return true
        default:
            return false
        }
    }
}
