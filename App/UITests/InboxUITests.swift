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
    func testEditTitleInDetailAndSwipeToDelete() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting"]
        app.launch()

        app.buttons["addTask"].tap()
        let field = app.textFields["quickAddField"]
        XCTAssertTrue(field.waitForExistence(timeout: 3))
        field.typeText("买牛奶\n")
        app.swipeDown(velocity: .fast)

        app.staticTexts["买牛奶"].tap()
        let title = app.textFields["detailTitle"]
        XCTAssertTrue(title.waitForExistence(timeout: 2))
        title.tap()
        title.typeText("和面包")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.staticTexts["买牛奶和面包"].waitForExistence(timeout: 2))

        app.staticTexts["买牛奶和面包"].swipeLeft()
        app.buttons["删除"].tap()
        XCTAssertFalse(app.staticTexts["买牛奶和面包"].waitForExistence(timeout: 1))
        XCTAssertFalse(app.staticTexts["openCount"].exists)
    }

    @MainActor
    func testTaskAddedFromTodayAppearsInTodayAndInbox() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting"]
        app.launch()

        app.buttons["openDrawer"].tap()
        app.buttons["今天"].tap()
        XCTAssertTrue(app.navigationBars["今天"].waitForExistence(timeout: 2))

        app.buttons["addTask"].tap()
        let field = app.textFields["quickAddField"]
        XCTAssertTrue(field.waitForExistence(timeout: 3))
        field.typeText("写周报\n")
        app.swipeDown(velocity: .fast)
        XCTAssertTrue(app.staticTexts["写周报"].waitForExistence(timeout: 2))
        XCTAssertEqual(app.staticTexts["openCount"].label, "1 个未完成")

        app.buttons["openDrawer"].tap()
        app.buttons["收集箱，1 个未完成"].tap()
        XCTAssertTrue(app.staticTexts["写周报"].waitForExistence(timeout: 2))
    }

    @MainActor
    func testDeletedTaskCanBeRestoredFromTrash() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting"]
        app.launch()

        app.buttons["addTask"].tap()
        let field = app.textFields["quickAddField"]
        XCTAssertTrue(field.waitForExistence(timeout: 3))
        field.typeText("交水费\n")
        app.swipeDown(velocity: .fast)

        app.staticTexts["交水费"].swipeLeft()
        app.buttons["删除"].tap()

        app.buttons["openDrawer"].tap()
        app.buttons["垃圾桶"].tap()
        let row = app.staticTexts["交水费"]
        XCTAssertTrue(row.waitForExistence(timeout: 2))
        row.swipeRight()
        app.buttons["恢复"].tap()

        app.buttons["openDrawer"].tap()
        app.buttons["收集箱，1 个未完成"].tap()
        XCTAssertTrue(app.staticTexts["交水费"].waitForExistence(timeout: 2))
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
