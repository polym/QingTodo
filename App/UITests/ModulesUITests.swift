import XCTest

/// Smoke tests for the top-level tabs and the Settings entry in the Tasks menu.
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
        let labels = app.tabBars.buttons.allElementsBoundByIndex.map(\.label)
        XCTAssertEqual(labels, ["日历", "任务", "目标进度", "闪念"])

        openTab("日历")
        XCTAssertTrue(app.buttons["calendarToday"].waitForExistence(timeout: 2))

        openTab("目标进度")
        XCTAssertTrue(app.navigationBars["目标进度"].waitForExistence(timeout: 2))

        openTab("闪念")
        XCTAssertTrue(app.staticTexts["闪念即将推出"].waitForExistence(timeout: 2))
    }

    @MainActor
    func testSettingsOpensFromMoreMenu() {
        openTab("任务")
        app.buttons["tasksMore"].tap()
        let settings = app.buttons["menu.settings"]
        XCTAssertTrue(settings.waitForExistence(timeout: 2), "Settings entry not found in the more menu")
        settings.tap()
        XCTAssertTrue(app.navigationBars["设置"].waitForExistence(timeout: 2))
        app.buttons["closeSettings"].tap()
        XCTAssertFalse(app.navigationBars["设置"].waitForExistence(timeout: 1))
    }
}
