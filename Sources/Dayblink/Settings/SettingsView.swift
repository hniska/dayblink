import KeyboardShortcuts
import SwiftUI

struct SettingsView: View {
    var body: some View {
        Form {
            KeyboardShortcuts.Recorder("Show agenda:", name: .togglePanel)
        }
        .padding(20)
        .frame(width: 420)
    }
}
