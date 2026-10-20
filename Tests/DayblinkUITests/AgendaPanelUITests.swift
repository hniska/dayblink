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

    private func launch(_ extra: [String] = []) {
        app = XCUIApplication()
        app.launchArguments = ["-useMockData", "YES", "-openPanelOnLaunch", "YES", "-mockScenario", "normal"] + extra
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
        XCTAssertTrue(element("section.inbox").exists)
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

    func testErrorBannerShows() {
        launch(["-mockScenario", "error"])
        XCTAssertTrue(element("errorBanner").waitForExistence(timeout: 2))
    }
}
