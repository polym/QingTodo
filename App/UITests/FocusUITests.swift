import XCTest

final class FocusUITests: XCTestCase {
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

    private func element(_ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    /// ▶ on a task card opens the focus page for it; closing a running focus leaves the bar
    /// above the tab bar, which opens the page again.
    @MainActor
    func testFocusFromTaskCard() {
        addTasks(["写周报"], in: app)
        let play = app.buttons["开始专注：写周报"]
        XCTAssertTrue(play.waitForExistence(timeout: 3), "No focus button on the card")
        play.tap()

        XCTAssertTrue(element("focusTarget").waitForExistence(timeout: 3))
        XCTAssertEqual(element("focusOutcome").label, "完成后记到「写周报」")
        app.buttons["focusPrimary"].tap()
        XCTAssertTrue(app.buttons["abandonFocus"].waitForExistence(timeout: 2))

        app.buttons["focusClose"].tap()
        let bar = app.buttons["focusMiniBar"]
        XCTAssertTrue(bar.waitForExistence(timeout: 3), "No focus bar after closing a running focus")
        XCTAssertTrue(app.buttons["回到专注：写周报"].exists)

        bar.tap()
        XCTAssertTrue(app.buttons["abandonFocus"].waitForExistence(timeout: 3))
        app.buttons["abandonFocus"].tap()
        app.buttons["focusClose"].tap()
        XCTAssertTrue(app.buttons["开始专注：写周报"].waitForExistence(timeout: 3))
        XCTAssertFalse(bar.exists)
    }

    /// A "专注时长" goal counts minutes and its tile starts a focus that says what it adds.
    @MainActor
    func testFocusGoal() {
        let tab = app.tabBars.buttons["目标进度"]
        XCTAssertTrue(tab.waitForExistence(timeout: 3))
        tab.tap()
        app.buttons["addGoal"].tap()
        let name = app.textFields["goalNameField"]
        XCTAssertTrue(name.waitForExistence(timeout: 2))
        waitForKeyboardFocus(name)
        name.typeText("学英语")
        app.buttons["goalType.focus"].tap()
        XCTAssertFalse(app.textFields["goalUnitField"].exists, "Focus goals have a fixed unit")
        let target = app.textFields["goalTargetField"]
        target.tap()
        target.typeText("600")
        app.buttons["createGoal"].tap()

        let play = app.buttons["开始专注：学英语"]
        XCTAssertTrue(play.waitForExistence(timeout: 3), "No focus button on the goal tile")
        XCTAssertFalse(app.buttons["quickCheckIn"].exists)
        play.tap()
        XCTAssertTrue(element("focusOutcome").waitForExistence(timeout: 3))
        XCTAssertEqual(element("focusOutcome").label, "完成后「学英语」+25 分钟")
        app.buttons["focusClose"].tap()
        XCTAssertTrue(play.waitForExistence(timeout: 3))
    }
}
