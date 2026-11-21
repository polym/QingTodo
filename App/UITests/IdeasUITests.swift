import XCTest

/// The Ideas tab: recording, the action sheet and undo.
final class IdeasUITests: XCTestCase {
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

    private var notes: XCUIElementQuery { app.descendants(matching: .any).matching(identifier: "ideaNote") }

    private func openIdeas() {
        let tab = app.tabBars.buttons["闪念"]
        XCTAssertTrue(tab.waitForExistence(timeout: 3))
        tab.tap()
        let composer = app.textFields["ideaComposer"]
        XCTAssertTrue(composer.waitForExistence(timeout: 2))
        wait(for: [expectation(for: NSPredicate(format: "hasKeyboardFocus == true"), evaluatedWith: composer)], timeout: 3)
    }

    private func segment(_ prefix: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", prefix)).firstMatch
    }

    private func openSheet(for label: String) {
        let note = notes.matching(NSPredicate(format: "label == %@", label)).firstMatch
        XCTAssertTrue(note.waitForExistence(timeout: 2), "Note \(label) not found")
        // While the composer has focus, the first tap on the wall only closes the keyboard.
        if app.keyboards.firstMatch.exists {
            note.tap()
            XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 2), "Tap outside did not close the keyboard")
            XCTAssertFalse(app.descendants(matching: .any)["ideaSheet"].exists, "Tap with the keyboard up opened the note")
        }
        note.tap()
        XCTAssertTrue(app.descendants(matching: .any)["ideaSheet"].waitForExistence(timeout: 2), "Action sheet did not open")
    }

    /// Return in the text ends editing, so one swipe on the sheet closes it.
    private func closeSheet() {
        let sheet = app.descendants(matching: .any)["ideaSheet"]
        // Drag from the grabber: a swipe inside the sheet scrolls its content instead.
        sheet.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.005))
            .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.98)))
        XCTAssertTrue(sheet.waitForNonExistence(timeout: 3), "Action sheet did not close")
    }

    @MainActor
    func testKeepMovesAnIdeaToOrganizedAndDeleteCanBeUndone() {
        openIdeas()
        app.typeText("试试用番茄钟写周报\n")
        XCTAssertTrue(notes.firstMatch.waitForExistence(timeout: 2))

        openSheet(for: "试试用番茄钟写周报")
        XCTAssertFalse(app.buttons["ideaRestore"].exists, "Pending ideas cannot be restored")
        app.buttons["ideaKeep"].tap()
        XCTAssertTrue(app.staticTexts["已留着"].waitForExistence(timeout: 2))
        XCTAssertEqual(notes.count, 0, "A kept idea leaves 待整理")

        segment("已整理").tap()
        XCTAssertTrue(notes.firstMatch.waitForExistence(timeout: 2))
        XCTAssertTrue((notes.firstMatch.value as? String ?? "").hasSuffix("，已留存"), "Status is read after the time")

        openSheet(for: "试试用番茄钟写周报")
        XCTAssertFalse(app.buttons["ideaKeep"].exists)
        XCTAssertTrue(app.buttons["ideaRestore"].exists)
        app.buttons["ideaDelete"].tap()
        XCTAssertTrue(app.staticTexts["已删除"].waitForExistence(timeout: 2))
        XCTAssertEqual(notes.count, 0)

        app.buttons["撤销"].tap()
        XCTAssertTrue(notes.firstMatch.waitForExistence(timeout: 2), "Undo brings the idea back")
    }

    @MainActor
    func testEditingInTheSheetUpdatesTheNoteAndBlankRestores() {
        openIdeas()
        app.typeText("买猫粮\n")
        openSheet(for: "买猫粮")

        let field = app.textFields["ideaSheetText"]
        // Tap past the text so the cursor lands at its end.
        field.coordinate(withNormalizedOffset: CGVector(dx: 0.97, dy: 0.5)).tap()
        app.typeText("和猫砂\n")
        closeSheet()
        XCTAssertTrue(notes.matching(NSPredicate(format: "label == %@", "买猫粮和猫砂")).firstMatch.waitForExistence(timeout: 3))

        openSheet(for: "买猫粮和猫砂")
        field.coordinate(withNormalizedOffset: CGVector(dx: 0.97, dy: 0.5)).tap()
        app.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 10) + "\n")
        closeSheet()
        XCTAssertTrue(
            notes.matching(NSPredicate(format: "label == %@", "买猫粮和猫砂")).firstMatch.waitForExistence(timeout: 3),
            "A blank edit keeps the saved text"
        )
    }

    @MainActor
    func testConvertingAnIdeaPutsItInTheInboxAndTagsTheNote() {
        openIdeas()
        app.typeText("写一篇为什么不用通知的短文\n")
        openSheet(for: "写一篇为什么不用通知的短文")
        app.buttons["ideaConvert"].tap()
        XCTAssertTrue(app.staticTexts["已转入收集箱"].waitForExistence(timeout: 2))
        XCTAssertEqual(notes.count, 0, "A converted idea leaves 待整理")

        segment("已整理").tap()
        XCTAssertTrue(notes.firstMatch.waitForExistence(timeout: 2))
        XCTAssertTrue((notes.firstMatch.value as? String ?? "").hasSuffix("，已转任务"))
        openSheet(for: "写一篇为什么不用通知的短文")
        XCTAssertFalse(app.buttons["ideaConvert"].exists, "A converted idea is not converted twice")
        closeSheet()

        app.tabBars.buttons["任务"].tap()
        let inbox = app.segmentedControls["tasksSegment"].buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "收集箱")).firstMatch
        XCTAssertTrue(inbox.waitForExistence(timeout: 2))
        inbox.tap()
        let task = app.buttons.matching(NSPredicate(format: "label == %@ AND identifier == 'taskRow'", "写一篇为什么不用通知的短文")).firstMatch
        XCTAssertTrue(task.waitForExistence(timeout: 3), "The converted task is in the Inbox")
    }

    private func waitForCard(_ label: String, file: StaticString = #filePath, line: UInt = #line) {
        let card = app.descendants(matching: .any)["triageCard"]
        let shows = NSPredicate(format: "label == %@", label)
        XCTAssertEqual(
            XCTWaiter.wait(for: [expectation(for: shows, evaluatedWith: card)], timeout: 3), .completed,
            "Card \(label) not shown", file: file, line: line
        )
    }

    @MainActor
    func testTriageRoundGoesOldestFirstAndUndoesStepByStep() {
        openIdeas()
        app.typeText("最早的念头\n")
        app.typeText("中间的念头\n")
        app.typeText("最新的念头\n")
        dragKeyboardDown(in: app)

        let start = app.buttons["startTriage"]
        XCTAssertTrue(start.waitForExistence(timeout: 2))
        start.tap()
        XCTAssertTrue(app.buttons["triageClose"].waitForExistence(timeout: 3))

        waitForCard("最早的念头")
        app.buttons["triageConvert"].tap()
        waitForCard("中间的念头")
        app.buttons["triageDelete"].tap()
        waitForCard("最新的念头")
        XCTAssertTrue(app.staticTexts["已删除"].waitForExistence(timeout: 2))

        app.buttons["triageUndo"].firstMatch.tap()
        waitForCard("中间的念头")
        app.buttons["triageKeep"].tap()
        waitForCard("最新的念头")
        app.buttons["triageKeep"].tap()

        XCTAssertTrue(app.staticTexts["都整理好了"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts["转入 1 条 · 留着 2 条 · 删除 0 条"].exists)
        app.buttons["triageDone"].tap()

        XCTAssertTrue(app.buttons["triageClose"].waitForNonExistence(timeout: 3))
        XCTAssertEqual(app.descendants(matching: .any)["ideasOverview"].label, "今天记了 3 条，脑子里很清爽")
        XCTAssertFalse(app.buttons["startTriage"].exists, "Nothing left to sort")
        XCTAssertEqual(notes.count, 0)
    }
}
