import SwiftUI

struct FooterBar: View {
    @Bindable var model: AgendaViewModel

    var body: some View {
        HStack(spacing: 8) {
            if model.isQuickAddActive {
                QuickAddTask(model: model)
            } else {
                Button {
                    model.beginQuickAdd()
                } label: {
                    Label("Add task", systemImage: "plus")
                        .font(.system(size: 12))
                }
                .buttonStyle(.borderless)
                .disabled(model.isOffline)
                .help(model.isOffline ? "Offline – changes are disabled" : "Add task (⌘N)")
                .accessibilityIdentifier("addTaskButton")
                Spacer()
                if model.isOffline {
                    Image(systemName: "wifi.slash")
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                }
                Text(model.syncStatusText)
                    .font(.system(size: 11))
                    .foregroundStyle(.tertiary)
                    .accessibilityIdentifier("syncStatus")
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .frame(minHeight: 36)
    }
}
