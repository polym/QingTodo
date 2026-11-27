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
        XCTAssertTrue(app.buttons["calendarTitle"].waitForExistence(timeout: 2))

        openTab("目标进度")
        XCTAssertTrue(app.navigationBars["目标进度"].waitForExistence(timeout: 2))

        openTab("闪念")
        XCTAssertTrue(app.textFields["ideaComposer"].waitForExistence(timeout: 2))
    }

    /// Switching to Ideas focuses the composer, so typing works without a tap, and Return
    /// keeps the keyboard up for the next idea.
    @MainActor
    func testIdeasTabFocusesComposerAndRecordsInARow() {
        openTab("闪念")
        let composer = app.textFields["ideaComposer"]
        XCTAssertTrue(composer.waitForExistence(timeout: 2))
        let focused = expectation(for: NSPredicate(format: "hasKeyboardFocus == true"), evaluatedWith: composer)
        wait(for: [focused], timeout: 3)

        app.typeText("买猫砂\n")
        app.typeText("周末去植物园\n")
        app.typeText("给阳台的绿萝换个大盆\n")

        let notes = app.descendants(matching: .any).matching(identifier: "ideaNote")
        XCTAssertTrue(notes.element(boundBy: 2).waitForExistence(timeout: 2))
        XCTAssertEqual(notes.count, 3)
        // One layout for both columns: element order is reading order, newest first.
        XCTAssertEqual((0..<3).map { notes.element(boundBy: $0).label }, ["给阳台的绿萝换个大盆", "周末去植物园", "买猫砂"])
        XCTAssertEqual(app.descendants(matching: .any)["ideasOverview"].label, "今天记了 3 条，待整理 3 条")
        XCTAssertTrue(app.keyboards.firstMatch.exists, "Keyboard stays up after Return")
        let remaining = composer.value as? String ?? ""
        XCTAssertFalse(remaining.contains("周末"), "Composer is cleared after recording")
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
