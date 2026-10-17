import XCTest

final class InboxUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testQuickAddCompleteAndUndo() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting"]
        app.launch()

        app.buttons["addTask"].tap()
        let field = app.textFields["quickAddField"]
        XCTAssertTrue(field.waitForExistence(timeout: 3))
        field.typeText("买牛奶\n")
        field.typeText("交水费\n")
        app.swipeDown(velocity: .fast)

        XCTAssertEqual(app.descendants(matching: .any).matching(identifier: "taskRow").count, 2)
        XCTAssertEqual(app.staticTexts["openCount"].label, "2 个未完成")

        app.buttons["标记为完成"].firstMatch.tap()
        XCTAssertTrue(app.buttons["undo"].waitForExistence(timeout: 2))
        app.buttons["undo"].tap()
        XCTAssertEqual(app.staticTexts["openCount"].label, "2 个未完成")
    }

    @MainActor
    func testCompletedGroupCollapsesAndReopens() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting"]
        app.launch()

        app.buttons["addTask"].tap()
        let field = app.textFields["quickAddField"]
        XCTAssertTrue(field.waitForExistence(timeout: 3))
        field.typeText("买牛奶\n")
        app.swipeDown(velocity: .fast)

        app.buttons["标记为完成"].firstMatch.tap()
        let header = app.buttons["completedHeader"]
        XCTAssertTrue(header.waitForExistence(timeout: 2))
        // Collapsed by default: the completed task is hidden.
        XCTAssertFalse(app.staticTexts["completedTaskRow"].exists)

        header.tap()
        XCTAssertTrue(app.staticTexts["completedTaskRow"].waitForExistence(timeout: 2))

        app.buttons["标记为未完成"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["taskRow"].waitForExistence(timeout: 2))
        XCTAssertEqual(app.staticTexts["openCount"].label, "1 个未完成")
    }
}
