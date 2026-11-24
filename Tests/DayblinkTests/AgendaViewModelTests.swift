import Foundation
import Testing
@testable import Dayblink

@MainActor
final class Clock {
    var now: Date
    init(_ now: Date) { self.now = now }
}

@MainActor
struct AgendaViewModelTests {
    let sthlm = calendar("Europe/Stockholm")

    func make(
        _ clock: Clock,
        scenario: MockAgendaRepository.Scenario = .normal,
        failActions: Bool = false
    ) -> (AgendaViewModel, MockAgendaRepository) {
        let cal = sthlm
        let repo = MockAgendaRepository(scenario: scenario, failActions: failActions, calendar: cal) { clock.now }
        repo.start()
        let vm = AgendaViewModel(repository: repo, clock: { clock.now }, calendar: { cal })
        return (vm, repo)
    }

    @Test func keepsSelectedDayForShortHides() {
        let clock = Clock(date("2026-10-20T08:00:00Z"))
        let (vm, _) = make(clock)
        vm.panelWillShow()
        vm.nextDay()
        vm.panelDidHide()
        clock.now += 5 * 60
        vm.panelWillShow()
        #expect(vm.selectedDay.description == "2026-10-21")
    }

    @Test func resetsToTodayAfterTenMinutesHidden() {
        let clock = Clock(date("2026-10-20T08:00:00Z"))
        let (vm, _) = make(clock)
        vm.panelWillShow()
        vm.nextDay()
        vm.panelDidHide()
        clock.now += 11 * 60
        vm.panelWillShow()
        #expect(vm.selectedDay.description == "2026-10-20")
    }

    @Test func lastViewedDaySettingKeepsDayAfterTimeout() {
        let clock = Clock(date("2026-10-20T08:00:00Z"))
        let (vm, _) = make(clock)
        vm.keepsDayAfterTimeout = { true }
        vm.nextDay()
        vm.panelDidHide()
        clock.now += 60 * 60
        vm.panelWillShow()
        #expect(vm.selectedDay.description == "2026-10-21")
    }

    @Test func resetsToTodayAfterMidnight() {
        let clock = Clock(date("2026-10-20T21:58:00Z")) // 23:58 Stockholm
        let (vm, _) = make(clock)
        vm.previousDay()
        vm.panelDidHide()
        clock.now += 4 * 60 // 00:02 on Oct 21
        vm.panelWillShow()
        #expect(vm.selectedDay.description == "2026-10-21")
    }

    @Test func spaceCompletesSelectedTaskAndUpdatesProgress() async throws {
        let clock = Clock(date("2026-10-20T08:00:00Z"))
        let (vm, _) = make(clock)
        vm.panelWillShow()
        #expect(vm.snapshot?.progress == TaskProgress(done: 2, total: 5))
        let firstOpen = try #require(vm.snapshot?.tasks.first)
        vm.select(.task(firstOpen.id))
        vm.toggleSelectedTask()
        try await Task.sleep(for: .milliseconds(50))
        #expect(vm.snapshot?.progress == TaskProgress(done: 3, total: 5))
    }

    @Test func failedCompletionRollsBackAndShowsBanner() async throws {
        let clock = Clock(date("2026-10-20T08:00:00Z"))
        let (vm, _) = make(clock, failActions: true)
        let task = try #require(vm.snapshot?.tasks.first)
        vm.toggle(task)
        try await Task.sleep(for: .milliseconds(400))
        #expect(vm.snapshot?.progress == TaskProgress(done: 2, total: 5))
        #expect(vm.errorBanner != nil)
    }

    @Test func offlineDisablesChanges() async throws {
        let clock = Clock(date("2026-10-20T08:00:00Z"))
        let (vm, _) = make(clock, scenario: .offline)
        let task = try #require(vm.snapshot?.tasks.first)
        vm.toggle(task)
        vm.beginQuickAdd()
        try await Task.sleep(for: .milliseconds(50))
        #expect(!vm.isQuickAddActive)
        #expect(vm.snapshot?.progress == TaskProgress(done: 2, total: 5))
        #expect(vm.errorBanner == "Offline – changes are disabled")
    }

    @Test func quickAddCreatesTaskOnSelectedDay() async throws {
        let clock = Clock(date("2026-10-20T08:00:00Z"))
        let (vm, _) = make(clock)
        vm.nextDay()
        vm.beginQuickAdd()
        vm.quickAddText = "  Write release notes "
        vm.submitQuickAdd(listID: "work")
        #expect(!vm.isQuickAddActive)
        try await Task.sleep(for: .milliseconds(50))
        #expect(vm.snapshot?.tasks.contains { $0.title == "Write release notes" } == true)
    }

    @Test func escClosesQuickAddBeforePanel() {
        let clock = Clock(date("2026-10-20T08:00:00Z"))
        let (vm, _) = make(clock)
        vm.beginQuickAdd()
        #expect(vm.handleCancel())
        #expect(!vm.isQuickAddActive)
        #expect(!vm.handleCancel())
    }

    @Test func enterOpensSelectedEventAndDismisses() throws {
        let clock = Clock(date("2026-10-20T08:00:00Z"))
        let (vm, _) = make(clock)
        var opened: [URL] = []
        var dismissed = false
        vm.openURL = { opened.append($0) }
        vm.dismiss = { dismissed = true }
        vm.moveSelection(down: true)
        vm.openSelected()
        #expect(opened.count == 1)
        #expect(dismissed)
    }

    @Test func taskWithoutLinkOpensGoogleTasks() throws {
        let clock = Clock(date("2026-10-20T08:00:00Z"))
        let (vm, repo) = make(clock)
        var opened: [URL] = []
        vm.openURL = { opened.append($0) }
        try #require(repo.tasks.isEmpty == false)
        let task = try #require(vm.snapshot?.tasks.first)
        vm.select(.task(task.id))
        vm.openSelected()
        #expect(opened.first != nil)
    }

    // MARK: - Month calendar

    @Test func monthArrowsChangeMonthButNotSelectedDay() {
        let clock = Clock(date("2026-10-20T08:00:00Z"))
        let (vm, _) = make(clock)
        #expect(vm.monthGrid.month == 10)
        vm.showMonth(offset: 1)
        #expect(vm.monthGrid.month == 11)
        #expect(vm.selectedDay.description == "2026-10-20")
        vm.showMonth(offset: -3)
        #expect(vm.monthGrid.year == 2026 && vm.monthGrid.month == 8)
    }

    @Test func nextDayAcrossMonthBorderMovesMonth() {
        let clock = Clock(date("2026-10-31T08:00:00Z"))
        let (vm, _) = make(clock)
        vm.nextDay()
        #expect(vm.selectedDay.description == "2026-11-01")
        #expect(vm.monthGrid.month == 11)
    }

    @Test func goToDayFromCalendarAndTodayBringMonthBack() {
        let clock = Clock(date("2026-10-20T08:00:00Z"))
        let (vm, _) = make(clock)
        vm.showMonth(offset: 3)
        vm.goToDay(AgendaDay(year: 2027, month: 1, day: 5, calendar: sthlm))
        #expect(vm.selectedDay.description == "2027-01-05")
        #expect(vm.monthGrid.year == 2027 && vm.monthGrid.month == 1)
        vm.goToToday()
        #expect(vm.monthGrid.year == 2026 && vm.monthGrid.month == 10)
    }

    @Test func monthResetsWithDayAfterTenMinutesHidden() {
        let clock = Clock(date("2026-10-20T08:00:00Z"))
        let (vm, _) = make(clock)
        vm.panelWillShow()
        vm.showMonth(offset: 2)
        vm.panelDidHide()
        clock.now += 11 * 60
        vm.panelWillShow()
        #expect(vm.monthGrid.month == 10)
    }

    @Test func loadingStateHasNoSnapshot() {
        let clock = Clock(date("2026-10-20T08:00:00Z"))
        let (vm, _) = make(clock, scenario: .loading)
        #expect(vm.snapshot == nil)
    }

    @Test func syncStatusText() {
        let clock = Clock(date("2026-10-20T08:00:00Z"))
        let (vm, _) = make(clock)
        #expect(vm.syncStatusText == "Synced 2 min ago")
        let (offline, _) = make(clock, scenario: .offline)
        #expect(offline.syncStatusText == "Offline")
    }
}
