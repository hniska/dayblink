import SwiftUI

struct TaskRow: View {
    let task: AgendaTask
    let isSelected: Bool
    var showDue = false
    var isDisabled = false
    let toggle: () -> Void

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Button(action: toggle) {
                Image(systemName: task.isCompleted ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 14))
                    .foregroundStyle(task.isCompleted ? Color.accentColor : .secondary)
            }
            .buttonStyle(.plain)
            .disabled(isDisabled)
            .help(isDisabled ? "Offline – changes are disabled" : task.isCompleted ? "Mark as not done" : "Mark as done")
            .accessibilityHidden(true)
            Text(task.title)
                .font(.system(size: 13))
                .strikethrough(task.isCompleted, color: .secondary)
                .foregroundStyle(task.isCompleted ? .secondary : .primary)
                .lineLimit(1)
            Spacer(minLength: 4)
            if showDue, let dueText {
                Text(dueText)
                    .font(.system(size: 11))
                    .foregroundStyle(.orange.opacity(0.85))
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(RowBackground(isSelected: isSelected))
        .padding(.horizontal, 6)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
        .accessibilityValue(task.isCompleted ? "done" : "open")
        .accessibilityIdentifier("task.\(task.id)")
        .accessibilityAddTraits(isSelected ? [.isSelected, .isButton] : .isButton)
        .accessibilityAction(named: task.isCompleted ? "Mark as not done" : "Mark as done", toggle)
    }

    private var dueDate: Date? {
        guard let due = task.due else { return nil }
        return Calendar.current.date(from: due)
    }

    private var dueText: String? {
        dueDate?.formatted(.dateTime.month(.abbreviated).day())
    }

    private var accessibilityText: String {
        var parts = [task.title]
        if showDue, let dueText { parts.append("due \(dueText)") }
        return parts.joined(separator: ", ")
    }
}
