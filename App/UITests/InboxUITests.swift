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
        addTasks(titles, in: app)
    }

    private func task(_ title: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label == %@ AND (identifier == 'taskRow' OR identifier == 'completedTaskRow')", title)).firstMatch
    }

    private func segment(_ title: String) -> XCUIElement {
        app.segmentedControls["tasksSegment"].buttons
            .matching(NSPredicate(format: "label BEGINSWITH %@", title)).firstMatch
    }

    private func openPage(_ title: String) {
        let button = segment(title)
        XCTAssertTrue(button.waitForExistence(timeout: 2), "Segment \(title) not found")
        button.tap()
    }

    private func openMenuItem(_ identifier: String) {
        app.buttons["tasksMore"].tap()
        let item = app.buttons[identifier]
        XCTAssertTrue(item.waitForExistence(timeout: 2), "Menu item \(identifier) not found")
        item.tap()
    }

    /// The open-task count shown on a segment, nil when it shows none.
    private func openCount(_ page: String) -> Int? {
        let button = segment(page)
        XCTAssertTrue(button.waitForExistence(timeout: 2), "Segment \(page) not found")
        let digits = button.label.filter(\.isNumber)
        return digits.isEmpty ? nil : Int(digits)
    }

    // MARK: Tests

    @MainActor
    func testQuickAddCompleteAndUndo() {
        openPage("收集箱")
        addTasks("买牛奶", "交水费")
        XCTAssertTrue(task("买牛奶").waitForExistence(timeout: 2))
        XCTAssertTrue(task("交水费").exists)
        XCTAssertEqual(openCount("收集箱"), 2)

        app.buttons.matching(NSPredicate(format: "identifier == 'taskCheckbox' AND label BEGINSWITH '完成：'")).firstMatch.tap()
        let undo = app.buttons["undo"]
        XCTAssertTrue(undo.waitForExistence(timeout: 2), "Undo toast did not appear")
        undo.tap()
        XCTAssertEqual(openCount("收集箱"), 2)
    }

    @MainActor
    func testEditTitleInPanelAndSwipeToDelete() {
        openPage("收集箱")
        addTasks("买牛奶")
        task("买牛奶").tap()

        let title = app.descendants(matching: .any)["panelTitle"]
        XCTAssertTrue(title.waitForExistence(timeout: 2), "Edit panel title field not found")
        // Tap the trailing edge so the cursor lands after the existing text, then append.
        title.coordinate(withNormalizedOffset: CGVector(dx: 0.98, dy: 0.5)).tap()
        title.typeText("和面包")
        app.buttons["panelDone"].tap()
        XCTAssertTrue(task("买牛奶和面包").waitForExistence(timeout: 2))

        task("买牛奶和面包").swipeLeft()
        app.buttons["删除"].tap()
        XCTAssertFalse(task("买牛奶和面包").waitForExistence(timeout: 1))
        XCTAssertNil(openCount("收集箱"))
    }

    @MainActor
    func testTaskAddedFromTaskCenterIsNotInInbox() {
        // The Tasks tab opens on the task center.
        XCTAssertTrue(app.navigationBars["任务中心"].waitForExistence(timeout: 2))

        addTasks("写周报")
        XCTAssertTrue(task("写周报").waitForExistence(timeout: 2))
        XCTAssertEqual(openCount("任务中心"), 1)

        // It is due today, so the Inbox (undated tasks only) does not list it (ADR 0005).
        openPage("收集箱")
        XCTAssertTrue(app.navigationBars["收集箱"].waitForExistence(timeout: 2))
        XCTAssertFalse(task("写周报").waitForExistence(timeout: 1))
    }

    @MainActor
    func testDeletedTaskCanBeRestoredFromTrash() {
        openPage("收集箱")
        addTasks("交水费")
        task("交水费").swipeLeft()
        app.buttons["删除"].tap()

        openMenuItem("menu.trash")
        // Swipe the whole cell; the label alone is too narrow to trigger the swipe action.
        let row = app.cells.containing(.staticText, identifier: "trashRow").firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 2), "Trashed task not listed")
        row.swipeRight()
        app.buttons["恢复"].tap()

        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(task("交水费").waitForExistence(timeout: 2))
    }

    @MainActor
    func testCompletedGroupCollapsesAndReopens() {
        openPage("收集箱")
        addTasks("买牛奶")
        app.buttons.matching(NSPredicate(format: "identifier == 'taskCheckbox' AND label BEGINSWITH '完成：'")).firstMatch.tap()

        let header = app.buttons["completedHeader"]
        XCTAssertTrue(header.waitForExistence(timeout: 2), "Completed header did not appear")
        // Collapsed by default: the completed task is hidden.
        XCTAssertFalse(app.buttons["completedTaskRow"].exists)

        header.tap()
        XCTAssertTrue(app.buttons["completedTaskRow"].waitForExistence(timeout: 2))

        app.buttons.matching(NSPredicate(format: "identifier == 'taskCheckbox' AND label BEGINSWITH '标记为未完成：'")).firstMatch.tap()
        XCTAssertTrue(task("买牛奶").waitForExistence(timeout: 2))
        XCTAssertEqual(openCount("收集箱"), 1)
    }

    @MainActor
    func testTaskCenterShowsCompletedTodayGroup() {
        XCTAssertTrue(app.navigationBars["任务中心"].waitForExistence(timeout: 2))
        addTasks("买牛奶")
        XCTAssertTrue(task("买牛奶").waitForExistence(timeout: 2))
        app.buttons.matching(NSPredicate(format: "identifier == 'taskCheckbox' AND label BEGINSWITH '完成：'")).firstMatch.tap()

        let header = app.buttons["completedHeader"]
        XCTAssertTrue(header.waitForExistence(timeout: 3), "Completed today header did not appear")
        XCTAssertEqual(header.label, "今天已完成，1 个")
        // Collapsed by default.
        XCTAssertFalse(app.buttons["completedTaskRow"].exists)
        header.tap()
        XCTAssertTrue(app.buttons["completedTaskRow"].waitForExistence(timeout: 2))

        app.buttons.matching(NSPredicate(format: "identifier == 'taskCheckbox' AND label BEGINSWITH '标记为未完成：'")).firstMatch.tap()
        XCTAssertTrue(task("买牛奶").waitForExistence(timeout: 2))
        XCTAssertEqual(openCount("任务中心"), 1)
    }

    /// spec-completion-time: moving a completion to yesterday keeps its time of day, and
    /// closing the panel says where it went, with undo.
    @MainActor
    func testMovingACompletionToYesterdayLeavesCompletedTodayWithUndo() {
        XCTAssertTrue(app.navigationBars["任务中心"].waitForExistence(timeout: 2))
        addTasks("交周报")
        app.buttons.matching(NSPredicate(format: "identifier == 'taskCheckbox' AND label BEGINSWITH '完成：'")).firstMatch.tap()
        let header = app.buttons["completedHeader"]
        XCTAssertTrue(header.waitForExistence(timeout: 3), "Completed today header did not appear")
        header.tap()
        let row = app.buttons["completedTaskRow"]
        XCTAssertTrue(row.waitForExistence(timeout: 2))
        row.tap()
        XCTAssertTrue(app.descendants(matching: .any)["editPanel"].waitForExistence(timeout: 2), "Edit panel did not open")

        let time = app.buttons["panelCompletedTime"]
        XCTAssertTrue(time.waitForExistence(timeout: 2))
        let timeBefore = time.label
        XCTAssertTrue(app.buttons["panelCompleted.today"].isSelected)
        app.buttons["panelCompleted.yesterday"].tap()
        XCTAssertTrue(app.buttons["panelCompleted.yesterday"].isSelected)
        XCTAssertEqual(time.label, timeBefore)

        app.buttons["panelDone"].tap()
        // The toast lasts a few seconds, so check it before anything else.
        let undo = app.buttons["undo"].firstMatch
        XCTAssertTrue(undo.waitForExistence(timeout: 3), "Undo toast did not appear")
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH '已改到 ' AND label ENDSWITH '完成'")).firstMatch.exists)
        XCTAssertTrue(row.waitForNonExistence(timeout: 2), "Task stayed in 今天已完成")
        undo.tap()
        XCTAssertTrue(header.waitForExistence(timeout: 2), "Undo did not bring the task back to today")
        XCTAssertEqual(header.label, "今天已完成，1 个")
    }

    @MainActor
    func testComposerAddsWithDateAndPriorityAndHintsWhereItWent() {
        openPage("收集箱")
        app.buttons["composer"].tap()
        let field = app.textFields["composerField"]
        XCTAssertTrue(field.waitForExistence(timeout: 3))
        waitForKeyboardFocus(field)
        // ASCII: CJK typed without Return stays as uncommitted IME text.
        field.typeText("Water bill")
        app.buttons["composerDate.today"].tap()
        app.buttons["composerPriority.high"].tap()
        app.buttons["composerSubmit"].tap()

        // Due today, so it leaves the Inbox. The hint wording is covered by LeaveHintTests;
        // it shows for 2 seconds, too short to rely on under a loaded simulator.
        let field2 = app.textFields["composerField"]
        XCTAssertEqual(field2.value as? String, field2.placeholderValue, "Composer did not submit")
        XCTAssertFalse(task("Water bill").waitForExistence(timeout: 1))

        dragKeyboardDown(in: app)
        openPage("任务中心")
        XCTAssertTrue(task("Water bill").waitForExistence(timeout: 2))
        XCTAssertTrue((task("Water bill").value as? String ?? "").contains("优先级高"))
    }

    @MainActor
    func testEditPanelChangesPriorityAndDeletesWithUndo() {
        addTasks("写周报")
        task("写周报").tap()
        XCTAssertTrue(app.descendants(matching: .any)["editPanel"].waitForExistence(timeout: 2), "Edit panel did not open")
        app.buttons["panelPriority.high"].tap()
        app.buttons["panelDone"].tap()
        XCTAssertTrue((task("写周报").value as? String ?? "").contains("优先级高"))

        task("写周报").tap()
        app.buttons["panelMore"].tap()
        app.buttons["删除"].tap()
        let undo = app.buttons["undo"]
        XCTAssertTrue(undo.waitForExistence(timeout: 3), "Undo toast did not appear")
        XCTAssertFalse(task("写周报").exists)
        undo.tap()
        XCTAssertTrue(task("写周报").waitForExistence(timeout: 2))
    }

    @MainActor
    func testSegmentedSwitchKeepsEachPage() {
        openPage("收集箱")
        addTasks("整理照片")
        openPage("任务中心")
        XCTAssertTrue(app.navigationBars["任务中心"].waitForExistence(timeout: 2))
        XCTAssertFalse(task("整理照片").exists)
        openPage("收集箱")
        XCTAssertTrue(task("整理照片").waitForExistence(timeout: 2))
    }
}
