import XCTest

final class SubtasksUITests: XCTestCase {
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

    private func task(_ title: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label == %@ AND identifier == 'taskRow'", title)).firstMatch
    }

    private func uncheckedSubtask() -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "identifier == 'subtaskCheckbox' AND label == '标记为完成'")).firstMatch
    }

    private func waitForValue(of element: XCUIElement, containing text: String) {
        let predicate = NSPredicate(format: "value CONTAINS %@", text)
        wait(for: [expectation(for: predicate, evaluatedWith: element)], timeout: 3)
    }

    @MainActor
    func testAddAndCheckSubtasksInDetailAndInList() {
        app.buttons["addTask"].tap()
        let quickAdd = app.textFields["quickAddField"]
        XCTAssertTrue(quickAdd.waitForExistence(timeout: 3))
        waitForKeyboardFocus(quickAdd)
        quickAdd.typeText("搬家\n")
        // A blank submit closes the sheet (same as InboxUITests.addTasks).
        quickAdd.typeText("\n")
        // Wait for the sheet to close; while it is open it swallows taps underneath.
        wait(for: [expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: quickAdd)], timeout: 3)
        XCTAssertTrue(task("搬家").waitForExistence(timeout: 3))

        // Detail: add two subtasks in a row, check the first one.
        task("搬家").tap()
        let detailField = app.textFields["subtaskAddField"]
        XCTAssertTrue(detailField.waitForExistence(timeout: 2), "Subtask field not found")
        detailField.tap()
        detailField.typeText("打包\n约车\n")
        XCTAssertTrue(uncheckedSubtask().waitForExistence(timeout: 2))
        uncheckedSubtask().tap()
        app.navigationBars.buttons.element(boundBy: 0).tap()

        let row = task("搬家")
        XCTAssertTrue(row.waitForExistence(timeout: 2))
        waitForValue(of: row, containing: "子任务已完成 1 项，共 2 项")

        // List: expand, check the remaining subtask, add one more inline.
        app.buttons["expandSubtasks"].tap()
        XCTAssertTrue(uncheckedSubtask().waitForExistence(timeout: 2), "Expanded subtasks not shown")
        uncheckedSubtask().tap()
        waitForValue(of: row, containing: "子任务已完成 2 项，共 2 项")

        let inlineField = app.textFields["subtaskInlineAddField"]
        XCTAssertTrue(inlineField.waitForExistence(timeout: 2), "Inline add field not shown")
        inlineField.tap()
        inlineField.typeText("退押金\n")
        waitForValue(of: row, containing: "子任务已完成 2 项，共 3 项")
    }

    @MainActor
    func testSwipeAddsFirstSubtaskAndEmptyExpansionCanCollapse() {
        app.buttons["addTask"].tap()
        let quickAdd = app.textFields["quickAddField"]
        XCTAssertTrue(quickAdd.waitForExistence(timeout: 3))
        waitForKeyboardFocus(quickAdd)
        quickAdd.typeText("买菜\n")
        quickAdd.typeText("\n")
        wait(for: [expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: quickAdd)], timeout: 3)

        let row = app.cells.containing(.button, identifier: "taskRow").firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 2))
        row.swipeRight()
        app.buttons["子任务"].tap()

        // The inline field appears with keyboard focus, ready to type.
        let field = app.textFields["subtaskInlineAddField"]
        XCTAssertTrue(field.waitForExistence(timeout: 2), "Inline add field not shown")
        let focused = NSPredicate(format: "hasKeyboardFocus == true")
        wait(for: [expectation(for: focused, evaluatedWith: field)], timeout: 3)

        // With no subtasks added, the expanded row can still be collapsed.
        let chevron = app.buttons["expandSubtasks"]
        XCTAssertTrue(chevron.isEnabled, "Chevron disabled on empty expanded row")
        chevron.tap()
        XCTAssertFalse(field.waitForExistence(timeout: 1))
    }
}
