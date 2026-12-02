import SwiftUI

struct TaskRow: View {
    let task: AgendaTask
    let isSelected: Bool
    var showDue = false
    var isDisabled = false
    let toggle: () -> Void

    @State private var isRowHovered = false
    @State private var isCheckHovered = false

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Button(action: toggle) {
                TaskCheckbox(isCompleted: task.isCompleted, isHovered: isCheckHovered && !isDisabled)
            }
            .buttonStyle(.plain)
            .disabled(isDisabled)
            .onHover { isCheckHovered = $0 }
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
        .animation(.easeOut(duration: 0.2), value: task.isCompleted)
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(RowBackground(isSelected: isSelected, isHighlighted: isRowHovered))
        .padding(.horizontal, 6)
        .contentShape(Rectangle())
        .onHover { isRowHovered = $0 }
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

/// The round "done" control.
/// Hover on an open task shows a check preview, so the user sees that a click completes it.
/// A click fills the circle with a small bounce.
struct TaskCheckbox: View {
    let isCompleted: Bool
    let isHovered: Bool

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: 14, weight: isHovered && !isCompleted ? .semibold : .regular))
            .foregroundStyle(color)
            .contentTransition(.symbolEffect(.replace))
            .symbolEffect(.bounce, value: isCompleted)
            .frame(width: 18, height: 18)
            .contentShape(Circle())
            .animation(.easeOut(duration: 0.12), value: isHovered)
    }

    private var symbol: String {
        if isCompleted { return "checkmark.circle.fill" }
        return isHovered ? "checkmark.circle" : "circle"
    }

    private var color: Color {
        if isCompleted { return Color.accentColor.opacity(isHovered ? 0.6 : 1) }
        return isHovered ? Color.accentColor : Color.secondary
    }
}
