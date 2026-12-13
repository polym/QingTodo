import XCTest

/// The Calendar tab reviews completed tasks and edits them in the Tasks tab's edit panel
/// (calendar EXPERIENCE.md).
final class CalendarUITests: XCTestCase {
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

    private func openInbox() {
        app.segmentedControls["tasksSegment"].buttons
            .matching(NSPredicate(format: "label BEGINSWITH %@", "收集箱")).firstMatch.tap()
    }

    @MainActor
    func testCompletedTaskShowsOnTodayAndCanBeMarkedNotDone() {
        openInbox()
        addTasks(["交物业费"], in: app)
        app.buttons.matching(NSPredicate(format: "identifier == 'taskCheckbox' AND label BEGINSWITH '完成：'")).firstMatch.tap()

        app.tabBars.buttons["日历"].tap()
        let entry = app.buttons.matching(identifier: "calendarEntry").firstMatch
        XCTAssertTrue(entry.waitForExistence(timeout: 3), "Completed task not on today's page")
        XCTAssertTrue(entry.label.hasPrefix("交物业费"))
        XCTAssertTrue(app.descendants(matching: .any)["daySummary"].exists)

        // A plain task opens in the Tasks tab's edit panel, which shows when it was done
        // as chips that can move it (spec-completion-time).
        entry.tap()
        XCTAssertTrue(app.descendants(matching: .any)["editPanel"].waitForExistence(timeout: 2), "Edit panel did not open")
        XCTAssertTrue(app.buttons["panelCompleted.today"].isSelected)
        let checkbox = app.buttons.matching(NSPredicate(format: "identifier == 'taskCheckbox' AND label BEGINSWITH '标记为未完成：'")).firstMatch
        XCTAssertTrue(checkbox.waitForExistence(timeout: 2))
        checkbox.tap()
        // The toast lasts 3 seconds, so check it before anything else.
        let undo = app.buttons["undo"].firstMatch
        XCTAssertTrue(undo.waitForExistence(timeout: 3), "Undo toast did not appear")
        XCTAssertTrue(app.staticTexts["已标记为未完成"].exists)
        undo.tap()

        app.buttons["panelDone"].tap()
        XCTAssertTrue(app.buttons.matching(identifier: "calendarEntry").firstMatch.waitForExistence(timeout: 2))
    }

    @MainActor
    func testMovingAPlannedTaskSaysWhereItWentWithUndo() {
        openInbox()
        addTasks(["取快递"], in: app)
        let row = app.buttons.matching(NSPredicate(format: "identifier == 'taskRow' AND label == '取快递'")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 2))
        row.tap()
        app.buttons["panelDate.tomorrow"].tap()
        app.buttons["panelDone"].tap()

        // Tomorrow is the next page of the day pager.
        app.tabBars.buttons["日历"].tap()
        XCTAssertTrue(app.buttons["calendarTitle"].waitForExistence(timeout: 2))
        // Swipe the day list (below the strip); off-screen pages also carry daySummary.
        let window = app.windows.firstMatch
        window.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.6))
            .press(forDuration: 0.05, thenDragTo: window.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.6)))
        let planned = app.descendants(matching: .any)["plannedTask"].firstMatch
        XCTAssertTrue(planned.waitForExistence(timeout: 3), "Planned task not on tomorrow's page")

        planned.tap()
        app.buttons["panelDate.today"].tap()
        app.buttons["panelDone"].tap()
        XCTAssertTrue(app.staticTexts["已安排到今天"].waitForExistence(timeout: 3), "Leave hint did not appear")
        XCTAssertFalse(planned.exists)
        app.buttons["undo"].firstMatch.tap()
        XCTAssertTrue(app.descendants(matching: .any)["plannedTask"].firstMatch.waitForExistence(timeout: 2), "Undo did not bring it back")
    }

    @MainActor
    func testUnfoldedMonthStaysOpenWhileBrowsing() {
        app.tabBars.buttons["日历"].tap()
        let title = app.buttons["calendarTitle"]
        XCTAssertTrue(title.waitForExistence(timeout: 2))
        // No page hierarchy: the first screen has no back button.
        XCTAssertFalse(app.navigationBars.buttons["BackButton"].exists)
        // Today is selected and in view, so there is no "今天" button.
        XCTAssertFalse(app.buttons["calendarToday"].exists)

        title.tap()
        let summary = app.staticTexts["calendarMonthSummary"]
        XCTAssertTrue(summary.waitForExistence(timeout: 2), "Month did not unfold")

        let day = app.buttons.matching(NSPredicate(format: "identifier == 'calendarDay' AND label BEGINSWITH '今天'")).firstMatch
        XCTAssertTrue(day.waitForExistence(timeout: 2))
        day.tap()
        XCTAssertFalse(summary.waitForNonExistence(timeout: 1), "Month folded after picking a day")

        // Swipe to the previous month; the title changes and "今天" comes back.
        let monthTitle = title.label
        day.swipeRight()
        let today = app.buttons["calendarToday"]
        XCTAssertTrue(today.waitForExistence(timeout: 2), "今天 did not appear in another month")
        XCTAssertNotEqual(title.label, monthTitle)

        today.tap()
        XCTAssertEqual(title.label, monthTitle)
        let selected = app.buttons.matching(NSPredicate(format: "identifier == 'calendarDay' AND label BEGINSWITH '今天' AND selected == true")).firstMatch
        XCTAssertTrue(selected.waitForExistence(timeout: 2), "Today is not selected")
        XCTAssertTrue(summary.exists, "今天 folded the month")

        title.tap()
        XCTAssertTrue(summary.waitForNonExistence(timeout: 2), "Month did not fold")
    }
}
