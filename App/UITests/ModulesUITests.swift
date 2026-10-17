import XCTest

/// Smoke tests for the Calendar, Focus, Habits and More tabs.
final class ModulesUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-uiTesting"]
        app.launch()
    }

    override func record(_ issue: XCTIssue) {
        if let app {
            print("=== Accessibility tree at failure ===\n\(app.debugDescription)")
        }
        super.record(issue)
    }

    private func openTab(_ title: String) {
        let tab = app.tabBars.buttons[title]
        XCTAssertTrue(tab.waitForExistence(timeout: 3), "Tab \(title) not found")
        tab.tap()
    }

    @MainActor
    func testEveryTabOpens() {
        openTab("日历")
        XCTAssertTrue(app.buttons["calendarToday"].waitForExistence(timeout: 2))

        openTab("专注")
        XCTAssertTrue(app.descendants(matching: .any)["focusRemaining"].waitForExistence(timeout: 2))
        XCTAssertTrue(app.buttons["focusPrimary"].exists)

        openTab("习惯")
        XCTAssertTrue(app.buttons["addHabit"].waitForExistence(timeout: 2))

        openTab("更多")
        XCTAssertTrue(app.navigationBars["更多"].waitForExistence(timeout: 2))
    }

    @MainActor
    func testAddHabitAndCheckInToday() {
        openTab("习惯")
        app.buttons["addHabit"].tap()

        let name = app.textFields["habitNameField"]
        XCTAssertTrue(name.waitForExistence(timeout: 2), "Habit name field not found")
        name.typeText("早起")
        app.buttons["saveHabit"].tap()

        let check = app.buttons["今天打卡"]
        XCTAssertTrue(check.waitForExistence(timeout: 2), "Check-in button not found")
        check.tap()
        XCTAssertTrue(app.buttons["取消今天的打卡"].waitForExistence(timeout: 2))
        XCTAssertEqual(app.buttons["habitRow"].value as? String, "连续 1 天")
    }

    @MainActor
    func testStartAndAbandonFocus() {
        openTab("专注")
        let primary = app.buttons["focusPrimary"]
        XCTAssertTrue(primary.waitForExistence(timeout: 2))
        primary.tap()
        XCTAssertTrue(app.buttons["abandonFocus"].waitForExistence(timeout: 2), "Timer did not start")
        app.buttons["abandonFocus"].tap()
        XCTAssertFalse(app.buttons["abandonFocus"].waitForExistence(timeout: 1))
    }
}
