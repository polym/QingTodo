import XCTest

/// The Calendar tab reviews completed tasks: complete one in the Inbox, find it on
/// today's page, mark it not done from its sheet and undo.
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

    @MainActor
    func testCompletedTaskShowsOnTodayAndCanBeMarkedNotDone() {
        app.segmentedControls["tasksSegment"].buttons
            .matching(NSPredicate(format: "label BEGINSWITH %@", "收集箱")).firstMatch.tap()
        app.buttons["addTask"].tap()
        let field = app.textFields["quickAddField"]
        XCTAssertTrue(field.waitForExistence(timeout: 3))
        waitForKeyboardFocus(field)
        field.typeText("交物业费\n")
        field.typeText("\n")
        let closed = expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: field)
        wait(for: [closed], timeout: 6)
        app.buttons.matching(NSPredicate(format: "identifier == 'taskCheckbox' AND label BEGINSWITH '完成：'")).firstMatch.tap()

        app.tabBars.buttons["日历"].tap()
        let entry = app.buttons.matching(identifier: "calendarEntry").firstMatch
        XCTAssertTrue(entry.waitForExistence(timeout: 3), "Completed task not on today's page")
        XCTAssertTrue(entry.label.hasPrefix("交物业费"))
        XCTAssertTrue(app.staticTexts["daySummary"].exists)

        entry.tap()
        let markOpen = app.buttons["标记为未完成"]
        XCTAssertTrue(markOpen.waitForExistence(timeout: 2))
        markOpen.tap()
        // The toast lasts 3 seconds, so check it before anything else.
        let undo = app.buttons["undo"]
        XCTAssertTrue(undo.waitForExistence(timeout: 3), "Undo toast did not appear")
        XCTAssertFalse(app.buttons.matching(identifier: "calendarEntry").firstMatch.exists)
        undo.tap()
        XCTAssertTrue(app.buttons.matching(identifier: "calendarEntry").firstMatch.waitForExistence(timeout: 2))
    }

    @MainActor
    func testMonthViewOpensADay() {
        app.tabBars.buttons["日历"].tap()
        XCTAssertTrue(app.buttons["calendarToday"].waitForExistence(timeout: 2))
        XCTAssertEqual(app.buttons.matching(identifier: "weekDay").count, 7)

        app.navigationBars.buttons.element(boundBy: 0).tap()
        let day = app.buttons.matching(identifier: "monthDay").firstMatch
        XCTAssertTrue(day.waitForExistence(timeout: 2), "Month view did not appear")
        day.tap()
        XCTAssertTrue(app.buttons.matching(identifier: "weekDay").firstMatch.waitForExistence(timeout: 2))
    }
}
