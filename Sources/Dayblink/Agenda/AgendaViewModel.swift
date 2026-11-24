import AppKit
import Foundation
import Observation

@MainActor
@Observable
final class AgendaViewModel {
    /// After the panel was hidden this long, the next open shows today again.
    static let resetAfterHidden: TimeInterval = 10 * 60

    let repository: any AgendaRepository
    private(set) var selectedDay: AgendaDay
    /// The month that the month calendar shows. The month arrows change it without a change of the selected day.
    private(set) var monthGrid: MonthGrid
    private(set) var selection = SelectionModel()
    var inboxExpanded = false
    var isQuickAddActive = false
    var quickAddText = ""
    var errorBanner: String?
    /// Changes when the panel opens, so the view can reset focus and scroll.
    private(set) var openCount = 0
    private(set) var now: Date

    @ObservationIgnored var settings: () -> AgendaSettings = { AgendaSettings() }
    /// Startup view "Last viewed day": do not go back to today after the panel was hidden for a long time.
    @ObservationIgnored var keepsDayAfterTimeout: () -> Bool = { false }
    @ObservationIgnored var openURL: (URL) -> Void = { NSWorkspace.shared.open($0) }
    @ObservationIgnored var dismiss: () -> Void = {}
    @ObservationIgnored private let clock: () -> Date
    @ObservationIgnored private let calendar: () -> Calendar
    @ObservationIgnored private var hiddenAt: Date?
    @ObservationIgnored private var todayWhenHidden: AgendaDay?

    init(
        repository: any AgendaRepository,
        clock: @escaping () -> Date = Date.init,
        calendar: @escaping () -> Calendar = { .current }
    ) {
        self.repository = repository
        self.clock = clock
        self.calendar = calendar
        let now = clock()
        self.now = now
        let today = AgendaDay.today(calendar: calendar(), now: now)
        selectedDay = today
        monthGrid = MonthGrid(containing: today)
    }

    var today: AgendaDay { AgendaDay.today(calendar: calendar(), now: now) }
    var isOffline: Bool { repository.syncStatus.isOffline }

    var snapshot: AgendaSnapshot? {
        guard repository.hasLoaded else { return nil }
        return AgendaBuilder.snapshot(
            events: repository.events,
            tasks: repository.tasks,
            day: selectedDay,
            now: now,
            settings: settings()
        )
    }

    var selectedItem: AgendaItemID? { selection.selected }

    var defaultTaskListID: String? {
        let lists = repository.taskLists.filter(\.isSelected)
        let last = UserDefaults.standard.string(forKey: PreferenceKey.lastTaskListID)
        return lists.first { $0.id == last }?.id ?? lists.first?.id
    }

    // MARK: - Panel lifecycle

    func panelWillShow() {
        now = clock()
        let today = self.today
        let hiddenTooLong = !keepsDayAfterTimeout()
            && (hiddenAt.map { now.timeIntervalSince($0) > Self.resetAfterHidden } ?? false)
        let dayChanged = todayWhenHidden.map { $0 != today } ?? false
        if hiddenTooLong || dayChanged {
            selectedDay = today
            monthGrid = MonthGrid(containing: today)
            selection.clear()
        }
        isQuickAddActive = false
        openCount += 1
        repository.panelDidOpen()
        repository.ensureLoaded(for: selectedDay)
        syncSelection()
    }

    func panelDidHide() {
        hiddenAt = clock()
        todayWhenHidden = AgendaDay.today(calendar: calendar(), now: hiddenAt!)
        isQuickAddActive = false
    }

    func tick() {
        now = clock()
    }

    // MARK: - Navigation

    func goToDay(_ day: AgendaDay) {
        selectedDay = day
        if !monthGrid.isInMonth(day) { monthGrid = MonthGrid(containing: day) }
        selection.clear()
        repository.ensureLoaded(for: day)
        syncSelection()
    }

    func previousDay() { goToDay(selectedDay.previous()) }
    func nextDay() { goToDay(selectedDay.next()) }
    func goToToday() { goToDay(today) }

    /// Month calendar arrows: shows another month, but keeps the selected day.
    func showMonth(offset: Int) {
        monthGrid = monthGrid.adding(months: offset)
    }

    func moveSelection(down: Bool) {
        syncSelection()
        if down { selection.moveDown() } else { selection.moveUp() }
    }

    func select(_ id: AgendaItemID) {
        syncSelection()
        selection.select(id)
    }

    /// Keeps the selection items in the same order as the visible rows.
    func syncSelection() {
        guard let snapshot else {
            selection.update(items: [])
            return
        }
        selection.update(items: snapshot.itemIDs(includeInbox: inboxExpanded))
    }

    func toggleInbox() {
        inboxExpanded.toggle()
        syncSelection()
    }

    // MARK: - Actions

    func openSelected() {
        guard let id = selection.selected, let snapshot else { return }
        switch id {
        case let .event(key):
            guard let url = snapshot.event(key: key)?.url else { return }
            openURL(url)
        case let .task(taskID):
            guard let task = snapshot.task(id: taskID) else { return }
            openURL(task.url ?? URL(string: "https://tasks.google.com/")!)
        }
        dismiss()
    }

    func toggleSelectedTask() {
        guard case let .task(taskID)? = selection.selected,
              let task = snapshot?.task(id: taskID) else { return }
        toggle(task)
    }

    func toggle(_ task: AgendaTask) {
        guard !isOffline else {
            errorBanner = "Offline – changes are disabled"
            return
        }
        Task {
            do {
                try await repository.setCompleted(!task.isCompleted, taskID: task.id)
            } catch {
                errorBanner = error.localizedDescription
            }
            syncSelection()
        }
    }

    func beginQuickAdd() {
        guard !isOffline else {
            errorBanner = "Offline – changes are disabled"
            return
        }
        isQuickAddActive = true
    }

    func cancelQuickAdd() {
        isQuickAddActive = false
        quickAddText = ""
    }

    func submitQuickAdd(listID: String?) {
        let title = quickAddText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty, let listID else { return }
        UserDefaults.standard.set(listID, forKey: PreferenceKey.lastTaskListID)
        quickAddText = ""
        isQuickAddActive = false
        let due = selectedDay.dateComponents
        Task {
            do {
                try await repository.addTask(title: title, listID: listID, due: due)
            } catch {
                errorBanner = error.localizedDescription
            }
            syncSelection()
        }
    }

    func refresh() {
        Task { await repository.refresh() }
    }

    /// Esc: closes quick-add first, then the panel.
    func handleCancel() -> Bool {
        if isQuickAddActive {
            cancelQuickAdd()
            return true
        }
        return false
    }

    // MARK: - Text

    var syncStatusText: String {
        switch repository.syncStatus {
        case .syncing: return "Syncing…"
        case .offline: return "Offline"
        case .failed: return "Sync failed"
        case let .idle(last):
            guard let last else { return "Not synced" }
            let minutes = Int(now.timeIntervalSince(last) / 60)
            return minutes < 1 ? "Synced just now" : "Synced \(minutes) min ago"
        }
    }

    var syncErrorMessage: String? {
        if case let .failed(message, _) = repository.syncStatus { return message }
        return nil
    }
}
