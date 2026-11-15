import XCTest

final class InboxUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-uiTesting"]
        app.launch()
    }

    /// Prints the accessibility tree on failure so the cause is visible in the log.
    override func record(_ issue: XCTIssue) {
        if let app {
            print("=== Accessibility tree at failure ===\n\(app.debugDescription)")
        }
        super.record(issue)
    }

    // MARK: Helpers

    private func addTasks(_ titles: String...) {
        app.buttons["addTask"].tap()
        let field = app.textFields["quickAddField"]
        XCTAssertTrue(field.waitForExistence(timeout: 3), "Quick Add field did not appear")
        for title in titles {
            field.typeText("\(title)\n")
        }
        // Submitting blank input closes the sheet. Wait until it is really gone: a sheet
        // left open covers the screen and makes every tap underneath miss.
        field.typeText("\n")
        let closed = expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: field)
        wait(for: [closed], timeout: 3)
    }

    private func task(_ title: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label == %@ AND (identifier == 'taskRow' OR identifier == 'completedTaskRow')", title)).firstMatch
    }

    private func openDrawerRow(_ title: String) {
        app.buttons["openDrawer"].tap()
        let row = app.buttons["drawer.\(title)"]
        XCTAssertTrue(row.waitForExistence(timeout: 2), "Drawer row \(title) not found")
        row.tap()
    }

    private func openCountLabel() -> String? {
        let badge = app.staticTexts["openCount"]
        return badge.waitForExistence(timeout: 1) ? badge.label : nil
    }

    // MARK: Tests

    @MainActor
    func testQuickAddCompleteAndUndo() {
        openDrawerRow("收集箱")
        addTasks("买牛奶", "交水费")
        XCTAssertTrue(task("买牛奶").waitForExistence(timeout: 2))
        XCTAssertTrue(task("交水费").exists)
        XCTAssertEqual(openCountLabel(), "2 个未完成")

        app.buttons["标记为完成"].firstMatch.tap()
        let undo = app.buttons["undo"]
        XCTAssertTrue(undo.waitForExistence(timeout: 2), "Undo toast did not appear")
        undo.tap()
        XCTAssertEqual(openCountLabel(), "2 个未完成")
    }

    @MainActor
    func testEditTitleInDetailAndSwipeToDelete() {
        openDrawerRow("收集箱")
        addTasks("买牛奶")
        task("买牛奶").tap()

        let title = app.descendants(matching: .any)["detailTitle"]
        XCTAssertTrue(title.waitForExistence(timeout: 2), "Detail title field not found")
        // Tap the trailing edge so the cursor lands after the existing text, then append.
        title.coordinate(withNormalizedOffset: CGVector(dx: 0.98, dy: 0.5)).tap()
        title.typeText("和面包")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(task("买牛奶和面包").waitForExistence(timeout: 2))

        task("买牛奶和面包").swipeLeft()
        app.buttons["删除"].tap()
        XCTAssertFalse(task("买牛奶和面包").waitForExistence(timeout: 1))
        XCTAssertNil(openCountLabel())
    }

    @MainActor
    func testTaskAddedFromTaskCenterIsNotInInbox() {
        // The Tasks tab opens on the task center.
        XCTAssertTrue(app.navigationBars["任务中心"].waitForExistence(timeout: 2))

        addTasks("写周报")
        XCTAssertTrue(task("写周报").waitForExistence(timeout: 2))
        XCTAssertEqual(openCountLabel(), "1 个未完成")

        // It is due today, so the Inbox (undated tasks only) does not list it (ADR 0005).
        openDrawerRow("收集箱")
        XCTAssertTrue(app.navigationBars["收集箱"].waitForExistence(timeout: 2))
        XCTAssertFalse(task("写周报").waitForExistence(timeout: 1))
    }

    @MainActor
    func testDeletedTaskCanBeRestoredFromTrash() {
        openDrawerRow("收集箱")
        addTasks("交水费")
        task("交水费").swipeLeft()
        app.buttons["删除"].tap()

        openDrawerRow("垃圾桶")
        // Swipe the whole cell; the label alone is too narrow to trigger the swipe action.
        let row = app.cells.containing(.staticText, identifier: "trashRow").firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 2), "Trashed task not listed")
        row.swipeRight()
        app.buttons["恢复"].tap()

        openDrawerRow("收集箱")
        XCTAssertTrue(task("交水费").waitForExistence(timeout: 2))
    }

    @MainActor
    func testCompletedGroupCollapsesAndReopens() {
        openDrawerRow("收集箱")
        addTasks("买牛奶")
        app.buttons["标记为完成"].firstMatch.tap()

        let header = app.buttons["completedHeader"]
        XCTAssertTrue(header.waitForExistence(timeout: 2), "Completed header did not appear")
        // Collapsed by default: the completed task is hidden.
        XCTAssertFalse(app.buttons["completedTaskRow"].exists)

        header.tap()
        XCTAssertTrue(app.buttons["completedTaskRow"].waitForExistence(timeout: 2))

        app.buttons["标记为未完成"].firstMatch.tap()
        XCTAssertTrue(task("买牛奶").waitForExistence(timeout: 2))
        XCTAssertEqual(openCountLabel(), "1 个未完成")
    }

    @MainActor
    func testTaskCenterShowsCompletedTodayGroup() {
        XCTAssertTrue(app.navigationBars["任务中心"].waitForExistence(timeout: 2))
        addTasks("买牛奶")
        XCTAssertTrue(task("买牛奶").waitForExistence(timeout: 2))
        app.buttons["标记为完成"].firstMatch.tap()

        let header = app.buttons["completedHeader"]
        XCTAssertTrue(header.waitForExistence(timeout: 3), "Completed today header did not appear")
        XCTAssertEqual(header.label, "今天已完成，1 个")
        // Collapsed by default.
        XCTAssertFalse(app.buttons["completedTaskRow"].exists)
        header.tap()
        XCTAssertTrue(app.buttons["completedTaskRow"].waitForExistence(timeout: 2))

        app.buttons["标记为未完成"].firstMatch.tap()
        XCTAssertTrue(task("买牛奶").waitForExistence(timeout: 2))
        XCTAssertEqual(openCountLabel(), "1 个未完成")
    }
}
