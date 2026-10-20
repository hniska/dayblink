import SwiftUI

struct SourcesSection: View {
    let repository: any AgendaRepository

    var body: some View {
        Form {
            Section("Calendars") {
                if repository.calendars.isEmpty { Text("No calendars").foregroundStyle(.secondary) }
                ForEach(repository.calendars) { source in
                    Toggle(isOn: Binding(
                        get: { source.isSelected },
                        set: { repository.setCalendar(source.id, selected: $0) }
                    )) {
                        HStack(spacing: 6) {
                            Circle().fill(Color(hex: source.color) ?? .accentColor).frame(width: 8, height: 8)
                            Text(source.name)
                            if source.isPrimary { Text("Primary").foregroundStyle(.tertiary) }
                        }
                    }
                }
            }
            Section("Task lists") {
                if repository.taskLists.isEmpty { Text("No task lists").foregroundStyle(.secondary) }
                ForEach(repository.taskLists) { list in
                    Toggle(list.name, isOn: Binding(
                        get: { list.isSelected },
                        set: { repository.setTaskList(list.id, selected: $0) }
                    ))
                }
            }
        }
        .formStyle(.grouped)
    }
}
