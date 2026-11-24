import AppKit
import KeyboardShortcuts
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private(set) var panelController: PanelController!
    private let settingsWindow = SettingsWindowController()
    private var environment: AppEnvironment { .shared }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let agenda = environment.agenda
        if UserDefaults.standard.bool(forKey: "resetPanelPosition") {
            PanelPositionStore.standard.reset()
        }
        panelController = PanelController(rootView: AgendaView(model: agenda) { [weak self] in
            self?.openSettings()
        })
        panelController.onShow = { agenda.panelWillShow() }
        panelController.onHide = { agenda.panelDidHide() }
        panelController.onCancel = { agenda.handleCancel() }
        panelController.setKeyEquivalentHandler { [weak self] event in
            self?.handleKeyEquivalent(event) ?? false
        }
        agenda.dismiss = { [weak self] in self?.panelController.hide() }

        environment.repository.start()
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
        settingsWindow.show(repository: environment.repository)
    }

    private func handleKeyEquivalent(_ event: NSEvent) -> Bool {
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        guard flags == .command else { return false }
        switch event.charactersIgnoringModifiers {
        case ",":
            openSettings()
        case "n":
            environment.agenda.beginQuickAdd()
        case "r":
            environment.agenda.refresh()
        case "q":
            // The panel does not activate the app, so the app menu does not always get ⌘Q.
            NSApp.terminate(nil)
        default:
            return false
        }
        return true
    }
}
