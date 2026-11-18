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
        app.buttons["openDrawer"].tap()
        app.buttons["drawer.收集箱"].tap()
        app.buttons["addTask"].tap()
        let field = app.textFields["quickAddField"]
        XCTAssertTrue(field.waitForExistence(timeout: 3))
        field.typeText("交物业费\n")
        field.typeText("\n")
        // Blank input closes the sheet; wait until the row underneath can be tapped.
        let check = app.buttons["标记为完成"].firstMatch
        let tappable = expectation(for: NSPredicate(format: "hittable == true"), evaluatedWith: check)
        wait(for: [tappable], timeout: 10)
        check.tap()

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
    func testUnfoldMonthAndPickADayFoldsItBack() {
        app.tabBars.buttons["日历"].tap()
        let title = app.buttons["calendarTitle"]
        XCTAssertTrue(title.waitForExistence(timeout: 2))
        // No page hierarchy: the first screen has no back button.
        XCTAssertFalse(app.navigationBars.buttons["BackButton"].exists)

        title.tap()
        XCTAssertTrue(app.staticTexts["calendarMonthSummary"].waitForExistence(timeout: 2), "Month did not unfold")
        XCTAssertTrue(app.buttons["上个月"].exists)

        let day = app.buttons.matching(NSPredicate(format: "identifier == 'calendarDay' AND label BEGINSWITH '今天'")).firstMatch
        XCTAssertTrue(day.waitForExistence(timeout: 2))
        day.tap()
        XCTAssertFalse(app.staticTexts["calendarMonthSummary"].waitForExistence(timeout: 1), "Month did not fold back")

        app.buttons["calendarToday"].tap()
        let today = app.buttons.matching(NSPredicate(format: "identifier == 'calendarDay' AND label BEGINSWITH '今天' AND selected == true")).firstMatch
        XCTAssertTrue(today.waitForExistence(timeout: 2), "Today is not selected")
    }
}
