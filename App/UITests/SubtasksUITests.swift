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
    func testAddAndCheckSubtasksInPanelAndInList() {
        addTasks(["搬家"], in: app)
        XCTAssertTrue(task("搬家").waitForExistence(timeout: 3))

        // Edit panel: add two subtasks in a row, check the first one.
        task("搬家").tap()
        let detailField = app.textFields["subtaskAddField"]
        XCTAssertTrue(detailField.waitForExistence(timeout: 2), "Subtask field not found")
        detailField.tap()
        detailField.typeText("打包\n")
        waitForKeyboardFocus(detailField)
        detailField.typeText("约车\n")
        XCTAssertTrue(uncheckedSubtask().waitForExistence(timeout: 2))
        // Adding follows the field, so earlier rows and the header may have scrolled above the
        // panel; a tap there would land on the backdrop and close it. Check the newest item,
        // right above the field, then scroll back up to "完成".
        let unchecked = app.buttons.matching(NSPredicate(format: "identifier == 'subtaskCheckbox' AND label == '标记为完成'"))
        unchecked.element(boundBy: unchecked.count - 1).tap()
        let done = app.buttons["panelDone"]
        for _ in 0..<3 where !done.isHittable { app.descendants(matching: .any)["editPanel"].swipeDown() }
        done.tap()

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
        addTasks(["买菜"], in: app)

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
