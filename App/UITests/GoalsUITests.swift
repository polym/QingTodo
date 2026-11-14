import XCTest

final class GoalsUITests: XCTestCase {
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

    private func goal(_ name: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "identifier == 'goalRow' AND label == %@", name)).firstMatch
    }

    private func openGoals() {
        let tab = app.tabBars.buttons["目标进度"]
        XCTAssertTrue(tab.waitForExistence(timeout: 3))
        tab.tap()
    }

    @MainActor
    func testCreateCounterAndChecklistGoals() {
        openGoals()
        XCTAssertTrue(app.descendants(matching: .any)["goalsEmpty"].waitForExistence(timeout: 2))

        app.buttons["addGoal"].tap()
        let name = app.textFields["goalNameField"]
        XCTAssertTrue(name.waitForExistence(timeout: 2))
        name.typeText("跑步")
        let create = app.buttons["createGoal"]
        // Counter goals need a target before they can be created.
        XCTAssertFalse(create.isEnabled)
        let target = app.textFields["goalTargetField"]
        target.tap()
        target.typeText("100")
        XCTAssertTrue(create.isEnabled)
        create.tap()

        let counter = goal("跑步")
        XCTAssertTrue(counter.waitForExistence(timeout: 2), "Counter goal not listed")
        XCTAssertEqual(counter.value as? String, "已完成 0，目标 100")

        app.buttons["addGoal"].tap()
        XCTAssertTrue(name.waitForExistence(timeout: 2))
        name.typeText("装修")
        app.buttons["清单"].tap()
        XCTAssertFalse(app.textFields["goalTargetField"].exists)
        create.tap()
        XCTAssertTrue(goal("装修").waitForExistence(timeout: 2), "Checklist goal not listed")

        // Goals do not show up as tasks.
        app.tabBars.buttons["任务"].tap()
        XCTAssertFalse(app.buttons.matching(NSPredicate(format: "label == '跑步'")).firstMatch.waitForExistence(timeout: 1))
    }
}
