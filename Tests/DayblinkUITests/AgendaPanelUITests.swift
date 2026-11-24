import AppKit
import XCTest

@MainActor
final class AgendaPanelUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() async throws {
        continueAfterFailure = false
    }

    override func tearDown() async throws {
        app?.terminate()
    }

    private func launch(_ extra: [String] = [], resetPosition: Bool = true) {
        app = XCUIApplication()
        app.launchArguments = ["-useMockData", "YES", "-openPanelOnLaunch", "YES", "-mockScenario", "normal",
                               "-resetPanelPosition", resetPosition ? "YES" : "NO"] + extra
        app.launch()
        XCTAssertTrue(panel.waitForExistence(timeout: 10), "Panel did not open")
    }

    private var panel: XCUIElement { app.dialogs["agendaPanel"] }
    private func element(_ id: String) -> XCUIElement { app.descendants(matching: .any)[id] }
    private func text(_ id: String) -> String {
        let e = element(id)
        return (e.value as? String).flatMap { $0.isEmpty ? nil : $0 } ?? e.label
    }
    private func key(_ key: XCUIKeyboardKey, _ flags: XCUIElement.KeyModifierFlags = [], times: Int = 1) {
        for _ in 0..<times { app.typeKey(key, modifierFlags: flags) }
    }

    func testSectionsShow() {
        launch()
        XCTAssertTrue(element("section.schedule").exists)
        XCTAssertTrue(element("section.tasks").exists)
        XCTAssertTrue(element("section.overdue").exists)
        // The Inbox header is inside its toggle button, so the button is the accessibility element.
        let inbox = element("inboxToggle")
        XCTAssertTrue(inbox.exists)
        XCTAssertEqual(inbox.label, "Inbox")
        XCTAssertEqual(inbox.value as? String, "2 tasks")
        XCTAssertTrue(element("event.standup").exists)
        XCTAssertTrue(element("task.o1").exists)
        XCTAssertTrue(text("dayTitle").hasPrefix("Today"))
    }

    func testArrowKeysMoveSelection() {
        launch()
        key(.downArrow)
        XCTAssertTrue(element("event.allday").isSelected)
        key(.downArrow)
        XCTAssertTrue(element("event.standup").isSelected)
        XCTAssertFalse(element("event.allday").isSelected)
        key(.upArrow)
        XCTAssertTrue(element("event.allday").isSelected)
    }

    func testSpaceCompletesTaskAndUpdatesProgress() {
        launch()
        let progress = element("section.tasks")
        XCTAssertEqual(progress.value as? String, "2 of 5 done")
        // 6 events on today, then the first open task.
        key(.downArrow, times: 7)
        XCTAssertTrue(element("task.t3").isSelected)
        key(.space)
        let done = NSPredicate(format: "value == %@", "3 of 5 done")
        expectation(for: done, evaluatedWith: progress)
        waitForExpectations(timeout: 3)
        XCTAssertEqual(element("task.t3").value as? String, "done")
    }

    func testCommandNAddsTask() {
        launch()
        key(.init("n"), .command)
        let field = element("quickAddField")
        XCTAssertTrue(field.waitForExistence(timeout: 2))
        field.typeText("Buy milk\r")
        let row = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", "Buy milk")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 3))
        XCTAssertEqual(element("section.tasks").value as? String, "2 of 6 done")
    }

    func testEscCancelsQuickAddThenHidesPanel() {
        launch()
        key(.init("n"), .command)
        XCTAssertTrue(element("quickAddField").waitForExistence(timeout: 2))
        key(.escape)
        XCTAssertTrue(element("addTaskButton").waitForExistence(timeout: 2))
        XCTAssertTrue(panel.exists)
        key(.escape)
        let gone = NSPredicate(format: "exists == false")
        expectation(for: gone, evaluatedWith: panel)
        waitForExpectations(timeout: 3)
    }

    func testLeftRightChangesDay() {
        launch()
        let todayTitle = text("dayTitle")
        XCTAssertTrue(todayTitle.hasPrefix("Today"))
        key(.rightArrow)
        XCTAssertNotEqual(text("dayTitle"), todayTitle)
        XCTAssertFalse(text("dayTitle").hasPrefix("Today"))
        XCTAssertTrue(element("todayButton").exists)
        XCTAssertTrue(element("event.dentist").exists)
        XCTAssertFalse(element("section.overdue").exists)
        key(.leftArrow)
        XCTAssertEqual(text("dayTitle"), todayTitle)
        key(.leftArrow)
        element("todayButton").click()
        XCTAssertEqual(text("dayTitle"), todayTitle)
    }

    func testTKeyGoesToToday() {
        launch()
        let todayTitle = text("dayTitle")
        key(.rightArrow, times: 2)
        XCTAssertNotEqual(text("dayTitle"), todayTitle)
        key(.init("t"))
        XCTAssertEqual(text("dayTitle"), todayTitle)
        key(.leftArrow)
        XCTAssertNotEqual(text("dayTitle"), todayTitle)
        key(.init("t"))
        XCTAssertEqual(text("dayTitle"), todayTitle)
    }

    private func dayID(_ offset: Int) -> (id: String, sameMonth: Bool) {
        let cal = Calendar.current
        let today = Date()
        let day = cal.date(byAdding: .day, value: offset, to: today)!
        let c = cal.dateComponents([.year, .month, .day], from: day)
        let id = String(format: "calendarDay.%04d-%02d-%02d", c.year!, c.month!, c.day!)
        return (id, cal.component(.month, from: today) == c.month!)
    }

    func testMonthCalendarSelectsDay() {
        launch()
        XCTAssertTrue(element("monthCalendar").exists)
        let todayTitle = text("dayTitle")
        XCTAssertTrue(element(dayID(0).id).isSelected)

        let target = dayID(2)
        if !target.sameMonth { element("nextMonth").click() }
        element(target.id).click()
        XCTAssertNotEqual(text("dayTitle"), todayTitle)
        XCTAssertFalse(text("dayTitle").hasPrefix("Today"))
        XCTAssertTrue(element(target.id).isSelected)

        // The calendar buttons do not take the keyboard focus from the list.
        key(.init("t"))
        XCTAssertEqual(text("dayTitle"), todayTitle)
        XCTAssertTrue(element(dayID(0).id).isSelected)
    }

    func testMonthArrowsKeepSelectedDay() {
        launch()
        let todayTitle = text("dayTitle")
        let month = text("monthTitle")
        element("nextMonth").click()
        XCTAssertNotEqual(text("monthTitle"), month)
        XCTAssertEqual(text("dayTitle"), todayTitle)
        element("previousMonth").click()
        element("previousMonth").click()
        XCTAssertNotEqual(text("monthTitle"), month)
        // A day change brings the calendar back to the month of that day.
        key(.init("t"))
        XCTAssertEqual(text("monthTitle"), month)
    }

    func testMonthCalendarHiddenBySetting() {
        launch(["-showMonthCalendar", "NO"])
        XCTAssertTrue(element("section.schedule").exists)
        XCTAssertFalse(element("monthCalendar").exists)
    }

    // MARK: - Quit and restart

    private func waitUntilNotRunning(_ app: XCUIApplication, timeout: TimeInterval = 5) {
        XCTAssertTrue(app.wait(for: .notRunning, timeout: timeout), "Dayblink did not quit")
    }

    func testCommandQQuits() {
        launch()
        key(.init("q"), .command)
        waitUntilNotRunning(app)
    }

    func testGearMenuQuits() {
        launch()
        let gear = element("settingsButton")
        gear.click()
        // The menu bar icon menu has the same items: look only in the gear menu.
        let quit = gear.menuItems["Quit Dayblink"]
        XCTAssertTrue(quit.waitForExistence(timeout: 2))
        XCTAssertTrue(gear.menuItems["Settings…"].exists)
        XCTAssertTrue(gear.menuItems["Refresh"].exists)
        XCTAssertTrue(gear.menuItems["Restart Dayblink"].exists)
        quit.click()
        waitUntilNotRunning(app)
    }

    func testGearMenuRestarts() throws {
        launch()
        let bundleID = "se.niska.dayblink"
        let before = Set(NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).map(\.processIdentifier))
        let gear = element("settingsButton")
        gear.click()
        let restart = gear.menuItems["Restart Dayblink"]
        XCTAssertTrue(restart.waitForExistence(timeout: 2))
        restart.click()
        waitUntilNotRunning(app)

        // A new process starts after the old one has quit.
        var started: NSRunningApplication?
        let deadline = Date().addingTimeInterval(10)
        while started == nil, Date() < deadline {
            started = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID)
                .first { !before.contains($0.processIdentifier) }
            if started == nil { RunLoop.current.run(until: Date().addingTimeInterval(0.2)) }
        }
        let relaunched = try XCTUnwrap(started, "Dayblink did not start again")
        defer { relaunched.forceTerminate() }

        // The new process keeps the launch arguments, so it shows the mock agenda again.
        let again = XCUIApplication(bundleIdentifier: bundleID)
        XCTAssertTrue(again.dialogs["agendaPanel"].waitForExistence(timeout: 10), "Panel did not open after restart")
    }

    func testDarkMode() {
        launch(["-AppleInterfaceStyle", "Dark"])
        XCTAssertTrue(element("section.schedule").exists)
        let shot = panel.screenshot()
        let attachment = XCTAttachment(screenshot: shot)
        attachment.name = "Agenda panel – dark"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    func testSignedOutState() {
        app = XCUIApplication()
        app.launchArguments = ["-useMockData", "YES", "-openPanelOnLaunch", "YES", "-mockScenario", "signedOut"]
        app.launch()
        XCTAssertTrue(panel.waitForExistence(timeout: 10))
        XCTAssertTrue(element("signedOutBanner").exists)
        XCTAssertTrue(element("connectButton").exists)
    }

    func testDragHeaderMovesPanelAndKeepsPosition() {
        launch()
        let before = panel.frame
        let title = element("dayTitle").coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        title.press(forDuration: 0.3, thenDragTo: title.withOffset(CGVector(dx: -120, dy: 80)))
        let moved = panel.frame
        XCTAssertEqual(moved.minX, before.minX - 120, accuracy: 3)
        XCTAssertEqual(moved.minY, before.minY + 80, accuracy: 3)
        XCTAssertEqual(moved.size, before.size)

        // Empty header space also moves the panel.
        let header = panel.coordinate(withNormalizedOffset: CGVector(dx: 0.6, dy: 0.03))
        header.press(forDuration: 0.3, thenDragTo: header.withOffset(CGVector(dx: 40, dy: 0)))
        XCTAssertEqual(panel.frame.minX, moved.minX + 40, accuracy: 3)
        let final = panel.frame

        // The next launch opens the panel where the user left it.
        app.terminate()
        launch(resetPosition: false)
        XCTAssertEqual(panel.frame.origin.x, final.origin.x, accuracy: 1)
        XCTAssertEqual(panel.frame.origin.y, final.origin.y, accuracy: 1)

        // A drag in the list does not move the panel.
        let list = element("agendaList").coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        list.press(forDuration: 0.3, thenDragTo: list.withOffset(CGVector(dx: 60, dy: 0)))
        XCTAssertEqual(panel.frame.origin.x, final.origin.x, accuracy: 1)
    }

    func testSettingsResetsPanelPosition() {
        launch()
        let before = panel.frame
        let title = element("dayTitle").coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        title.press(forDuration: 0.3, thenDragTo: title.withOffset(CGVector(dx: 150, dy: 0)))
        XCTAssertNotEqual(panel.frame.origin.x, before.origin.x, accuracy: 3)

        key(.init(","), .command)
        let window = app.windows["settingsWindow"]
        XCTAssertTrue(window.waitForExistence(timeout: 5))
        window.tabs["General"].click()
        let reset = element("resetPanelPosition")
        XCTAssertTrue(reset.waitForExistence(timeout: 3))
        let attachment = XCTAttachment(screenshot: window.screenshot())
        attachment.name = "Settings – General"
        attachment.lifetime = .keepAlways
        add(attachment)
        reset.click()

        app.terminate()
        launch(resetPosition: false)
        XCTAssertEqual(panel.frame.origin.x, before.origin.x, accuracy: 1)
        XCTAssertEqual(panel.frame.origin.y, before.origin.y, accuracy: 1)
    }

    func testErrorBannerShows() {
        launch(["-mockScenario", "error"])
        XCTAssertTrue(element("errorBanner").waitForExistence(timeout: 2))
    }
}
