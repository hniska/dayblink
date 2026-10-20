import Foundation

enum AgendaBuilder {
    static func snapshot(
        events: [AgendaEvent],
        tasks: [AgendaTask],
        day: AgendaDay,
        now: Date,
        settings: AgendaSettings
    ) -> AgendaSnapshot {
        let isToday = day.contains(now)
        let schedule = EventDayFilter.events(events, on: day)

        var dueOnDay: [AgendaTask] = []
        var overdue: [AgendaTask] = []
        var inbox: [AgendaTask] = []
        for task in tasks {
            if task.dueOrdinal == day.ordinal {
                dueOnDay.append(task)
                continue
            }
            switch TaskDateClassifier.bucket(task, for: day) {
            case .overdue where isToday: overdue.append(task)
            case .undated where settings.showUndatedTasks: inbox.append(task)
            default: break
            }
        }

        let open = dueOnDay.filter { !$0.isCompleted }.sorted(by: taskOrder)
        let done = dueOnDay.filter(\.isCompleted).sorted(by: taskOrder)
        overdue.sort { ($0.dueOrdinal ?? 0, $0.position ?? "", $0.id) < ($1.dueOrdinal ?? 0, $1.position ?? "", $1.id) }
        inbox.sort(by: taskOrder)

        var current: AgendaEvent.Key?
        var next: AgendaEvent.Key?
        if isToday {
            let timed = schedule.filter { !$0.isAllDay }
            current = timed.first { $0.start <= now && now < $0.end }?.key
            next = timed.first { $0.start > now }?.key
        }

        return AgendaSnapshot(
            day: day,
            isToday: isToday,
            schedule: schedule,
            tasks: open + done,
            overdue: overdue,
            inbox: inbox,
            currentEventID: current,
            nextEventID: next,
            progress: TaskProgress(done: done.count, total: dueOnDay.count)
        )
    }

    private static func taskOrder(_ a: AgendaTask, _ b: AgendaTask) -> Bool {
        (a.listId, a.position ?? "", a.id) < (b.listId, b.position ?? "", b.id)
    }
}
