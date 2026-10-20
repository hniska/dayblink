import SwiftUI

struct QuickAddTask: View {
    @Bindable var model: AgendaViewModel
    @State private var listID: String?
    @FocusState private var focused: Bool

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "plus.circle")
                .foregroundStyle(.secondary)
            TextField("New task", text: $model.quickAddText)
                .textFieldStyle(.plain)
                .font(.system(size: 13))
                .focused($focused)
                .onSubmit { model.submitQuickAdd(listID: listID ?? model.defaultTaskListID) }
                .onExitCommand { model.cancelQuickAdd() }
                .accessibilityIdentifier("quickAddField")
            Picker("List", selection: Binding(
                get: { listID ?? model.defaultTaskListID ?? "" },
                set: { listID = $0 }
            )) {
                ForEach(model.repository.taskLists.filter(\.isSelected)) { list in
                    Text(list.name).tag(list.id)
                }
            }
            .labelsHidden()
            .pickerStyle(.menu)
            .fixedSize()
            .controlSize(.small)
            .accessibilityIdentifier("quickAddList")
        }
        // Focus after the field is in the window, otherwise the request is lost.
        .onAppear { DispatchQueue.main.async { focused = true } }
    }
}
