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
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "identifier == 'goalsHero' AND label CONTAINS '还没有目标'")).firstMatch.waitForExistence(timeout: 2))

        app.buttons["addGoal"].tap()
        let name = app.textFields["goalNameField"]
        XCTAssertTrue(name.waitForExistence(timeout: 2))
        waitForKeyboardFocus(name)
        name.typeText("跑步")
        let create = app.buttons["createGoal"]
        // The type cards default to counting.
        XCTAssertTrue(app.buttons["goalType.counter"].isSelected)
        XCTAssertFalse(app.buttons["goalType.checklist"].isSelected)
        // Counter goals need a target before they can be created.
        XCTAssertFalse(create.isEnabled)
        let target = app.textFields["goalTargetField"]
        target.tap()
        target.typeText("100")
        XCTAssertTrue(create.isEnabled)
        create.tap()

        let counter = goal("跑步")
        XCTAssertTrue(counter.waitForExistence(timeout: 2), "Counter goal not listed")
        XCTAssertEqual(counter.value as? String, "已完成 0，目标 100，还差 100，本周还没打卡")

        app.buttons["addGoal"].tap()
        XCTAssertTrue(name.waitForExistence(timeout: 2))
        waitForKeyboardFocus(name)
        name.typeText("装修")
        app.buttons["goalType.checklist"].tap()
        XCTAssertFalse(app.textFields["goalTargetField"].exists)
        create.tap()
        // Checklist goals open their detail right away.
        XCTAssertTrue(app.textFields["subtaskAddField"].waitForExistence(timeout: 3))
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(goal("装修").waitForExistence(timeout: 2), "Checklist goal not listed")

        // Goals do not show up as tasks.
        app.tabBars.buttons["任务"].tap()
        XCTAssertFalse(app.buttons.matching(NSPredicate(format: "label == '跑步'")).firstMatch.waitForExistence(timeout: 1))
    }

    private func createCounterGoal(_ name: String, target: String, unit: String? = nil) {
        app.buttons["addGoal"].tap()
        let field = app.textFields["goalNameField"]
        XCTAssertTrue(field.waitForExistence(timeout: 2))
        waitForKeyboardFocus(field)
        field.typeText(name)
        let targetField = app.textFields["goalTargetField"]
        targetField.tap()
        targetField.typeText(target)
        if let unit {
            let unitField = app.textFields["goalUnitField"]
            unitField.tap()
            waitForKeyboardFocus(unitField)
            unitField.typeText(unit)
        }
        app.buttons["createGoal"].tap()
        XCTAssertTrue(goal(name).waitForExistence(timeout: 2))
        // A long press while the sheet is still sliding away is lost; wait until it is gone.
        wait(for: [expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: field)], timeout: 3)
    }

    private func checkIn(_ amount: String, expectingDefault expected: String) {
        // A long press on "+N" opens the amount sheet; a tap would check in right away.
        let field = app.textFields["checkInAmountField"]
        // A press that lands while a just-added row is still animating in is cancelled;
        // press again once before failing.
        for _ in 0..<2 where !field.exists {
            app.buttons["quickCheckIn"].firstMatch.press(forDuration: 0.8)
            _ = field.waitForExistence(timeout: 3)
        }
        XCTAssertTrue(field.exists, "Check-in sheet did not open")
        XCTAssertEqual(field.value as? String, expected)
        // Tap the trailing edge so the cursor lands after the pre-filled amount on every
        // screen width; a centered tap can put it before the digits.
        field.coordinate(withNormalizedOffset: CGVector(dx: 0.98, dy: 0.5)).tap()
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 4) + amount)
        app.buttons["confirmCheckIn"].tap()
        XCTAssertFalse(field.waitForExistence(timeout: 2) && field.isHittable)
    }

    private func waitForValue(_ element: XCUIElement, _ value: String) {
        // Goal rows add what is left after the progress ("…，还差 7"); detail's hero does not.
        let predicate = NSPredicate(format: "value == %@ OR value BEGINSWITH %@", value, value + "，")
        wait(for: [expectation(for: predicate, evaluatedWith: element)], timeout: 3)
    }

    @MainActor
    func testCounterCheckInsLinkWithGeneratedTasks() {
        openGoals()
        createCounterGoal("跑步", target: "10")
        checkIn("3", expectingDefault: "1")
        waitForValue(goal("跑步"), "已完成 3，目标 10")
        // The sheet remembers the last amount.
        checkIn("2", expectingDefault: "3")
        waitForValue(goal("跑步"), "已完成 5，目标 10")

        // Both check-ins show up as completed tasks today.
        app.tabBars.buttons["任务"].tap()
        let header = app.buttons["completedHeader"]
        XCTAssertTrue(header.waitForExistence(timeout: 2))
        XCTAssertEqual(header.label, "今天已完成，2 个")
        header.tap()
        let generated = app.cells.containing(.button, identifier: "completedTaskRow")
            .containing(NSPredicate(format: "label == '跑步 +3'")).firstMatch
        XCTAssertTrue(generated.waitForExistence(timeout: 2), "Generated task not listed")

        // Unchecking it undoes that check-in.
        generated.buttons["taskCheckbox"].tap()
        XCTAssertTrue(app.staticTexts["已撤销打卡"].waitForExistence(timeout: 2))
        app.tabBars.buttons["目标进度"].tap()
        waitForValue(goal("跑步"), "已完成 2，目标 10")

        // The log in detail lists the remaining check-in; deleting it removes its task.
        goal("跑步").tap()
        let log = app.cells.containing(.any, identifier: "checkInLogRow").firstMatch
        XCTAssertTrue(log.waitForExistence(timeout: 2), "Check-in log row not shown")
        log.swipeLeft()
        app.buttons["删除"].tap()
        waitForValue(app.descendants(matching: .any)["goalHero"], "已完成 0，目标 10")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        app.tabBars.buttons["任务"].tap()
        XCTAssertFalse(app.buttons["completedHeader"].waitForExistence(timeout: 1))
    }

    @MainActor
    func testQuickCheckInUsesLastAmountAndSheetChipsSetIt() {
        openGoals()
        createCounterGoal("背单词", target: "100")
        let quick = app.buttons["quickCheckIn"].firstMatch
        XCTAssertEqual(quick.label, "打卡 1")
        quick.tap()
        waitForValue(goal("背单词"), "已完成 1，目标 100")
        XCTAssertTrue(app.staticTexts["已打卡 背单词 +1"].waitForExistence(timeout: 2))

        // The sheet opens without the keyboard; a chip sets the amount and the preview follows.
        quick.press(forDuration: 0.8)
        let chip = app.buttons["amountChip.20"]
        XCTAssertTrue(chip.waitForExistence(timeout: 2), "Amount sheet did not open")
        XCTAssertFalse(app.keyboards.firstMatch.exists, "Keyboard should wait for a tap on the number")
        chip.tap()
        XCTAssertTrue(app.staticTexts["打卡后 1 → 21，还差 79"].exists)
        app.buttons["confirmCheckIn"].tap()
        waitForValue(goal("背单词"), "已完成 21，目标 100")

        // The quick button now repeats the last amount; after today's check-in it says so too.
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "identifier == 'quickCheckIn' AND label == '今天已打卡，再打卡 20'")).firstMatch.waitForExistence(timeout: 2))
        // A tap after a long press still checks in (the long press must not swallow it).
        quick.tap()
        waitForValue(goal("背单词"), "已完成 41，目标 100")
    }

    @MainActor
    func testReachingTheTotalCelebratesOnceAndOffersToFinish() {
        openGoals()
        createCounterGoal("跑步", target: "2")
        let quick = app.buttons["quickCheckIn"].firstMatch
        quick.tap()
        waitForValue(goal("跑步"), "已完成 1，目标 2")
        XCTAssertFalse(app.descendants(matching: .any)["celebration"].exists)

        // The check-in that reaches the total celebrates; its toast waits for the card.
        quick.tap()
        let celebration = app.descendants(matching: .any)["celebration"]
        XCTAssertTrue(celebration.waitForExistence(timeout: 2), "Celebration card not shown")
        XCTAssertTrue(app.staticTexts["跑步 达成了！"].exists)
        app.buttons["celebrationContinue"].tap()
        XCTAssertTrue(app.staticTexts["已打卡 跑步 +1"].waitForExistence(timeout: 2), "Check-in toast not shown after the card")

        // Going past the total does not celebrate again; the row offers to finish.
        quick.tap()
        waitForValue(goal("跑步"), "已完成 3，目标 2")
        XCTAssertFalse(celebration.exists)
        // The tile marks it reached; finishing is offered in detail.
        XCTAssertTrue((goal("跑步").value as? String ?? "").contains("已达成"))
        goal("跑步").tap()
        let finish = app.buttons["reachedComplete"]
        XCTAssertTrue(finish.waitForExistence(timeout: 2), "Reached goals offer to finish in detail")
        finish.tap()
        XCTAssertTrue(app.staticTexts["目标已完成"].waitForExistence(timeout: 2))
        XCTAssertFalse(app.buttons["dockQuickCheckIn"].exists)
    }

    @MainActor
    func testUnitFollowsNumbersInRowsToastsAndGeneratedTasks() {
        openGoals()
        createCounterGoal("读书", target: "10", unit: "本")
        let quick = app.buttons["quickCheckIn"].firstMatch
        XCTAssertEqual(quick.label, "打卡 1 本")
        quick.tap()
        XCTAssertTrue(app.staticTexts["已打卡 读书 +1 本"].waitForExistence(timeout: 2), "Toast without unit")
        waitForValue(goal("读书"), "已完成 1 本，目标 10 本")
        XCTAssertEqual(goal("读书").value as? String, "已完成 1 本，目标 10 本，还差 9 本，今天已打卡")

        app.tabBars.buttons["任务"].tap()
        let header = app.buttons["completedHeader"]
        XCTAssertTrue(header.waitForExistence(timeout: 2))
        header.tap()
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "identifier == 'completedTaskRow' AND label == '读书 +1 本'")).firstMatch.waitForExistence(timeout: 2))
    }

    @MainActor
    func testDetailShowsPaceWeekChartAndLogByDay() {
        openGoals()
        createCounterGoal("跳绳", target: "100", unit: "个")
        let quick = app.buttons["quickCheckIn"].firstMatch
        quick.tap()
        waitForValue(goal("跳绳"), "已完成 1 个，目标 100 个")
        quick.tap()
        waitForValue(goal("跳绳"), "已完成 2 个，目标 100 个")

        goal("跳绳").tap()
        let chart = app.descendants(matching: .any)["weekChart"]
        XCTAssertTrue(chart.waitForExistence(timeout: 2), "Week chart not shown")
        XCTAssertTrue((chart.value as? String ?? "").hasPrefix("共 2 个"), "Chart total: \(chart.value ?? "nil")")
        // One day of history: the average only, no projected date yet.
        XCTAssertEqual(app.descendants(matching: .any)["paceTile"].label, "日均 2.0 个")
        let header = app.descendants(matching: .any)["checkInDayHeader"]
        XCTAssertTrue(header.exists)
        XCTAssertTrue(header.label.contains("今天") && header.label.contains("+2 个"), "Day header: \(header.label)")
        XCTAssertEqual(app.cells.containing(.any, identifier: "checkInLogRow").count, 2)
    }

    /// A new counter goal with one check-in, its detail open; returns the log row's cell.
    private func openDetailWithOneCheckIn() -> XCUIElement {
        openGoals()
        createCounterGoal("跳绳", target: "100")
        app.buttons["quickCheckIn"].firstMatch.tap()
        waitForValue(goal("跳绳"), "已完成 1，目标 100")
        goal("跳绳").tap()
        let row = app.cells.containing(.any, identifier: "checkInLogRow").firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 2))
        return row
    }

    /// Opens the time sheet by tapping the log row, then the 时间 row's wheel.
    private func openClockWheel() -> XCUIElement {
        app.buttons["checkInLogRow"].firstMatch.tap()
        XCTAssertTrue(app.buttons["saveCheckInTime"].waitForExistence(timeout: 2), "Time sheet not shown")
        XCTAssertFalse(app.pickerWheels.firstMatch.exists, "Both rows should start collapsed")
        app.buttons["checkInTimeRow"].tap()
        let hourWheel = app.pickerWheels.element(boundBy: 0)
        XCTAssertTrue(hourWheel.waitForExistence(timeout: 2), "Clock wheel not shown")
        return hourWheel
    }

    @MainActor
    func testTappingALogRowMovesItsTimeAndUndoPutsItBack() throws {
        // A new goal can only move check-ins earlier today; right after midnight there is no room.
        try XCTSkipIf(Calendar.current.component(.hour, from: .now) == 0, "No earlier hour today")
        let row = openDetailWithOneCheckIn()
        let before = row.descendants(matching: .any)["checkInLogRow"].label
        let hour = Calendar.current.component(.hour, from: .now)
        openClockWheel().adjust(toPickerWheelValue: String(format: "%02d", hour - 1))
        app.buttons["saveCheckInTime"].tap()

        let toast = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH '已改到'")).firstMatch
        XCTAssertTrue(toast.waitForExistence(timeout: 2), "Move toast not shown")
        XCTAssertTrue(toast.label.contains("\(String(format: "%02d", hour - 1)):"), "Toast: \(toast.label)")
        XCTAssertNotEqual(app.descendants(matching: .any)["checkInLogRow"].firstMatch.label, before, "Row time did not change")
        waitForValue(app.descendants(matching: .any)["goalHero"], "已完成 1，目标 100")

        app.buttons["撤销"].tap()
        let restored = app.descendants(matching: .any).matching(NSPredicate(format: "identifier == 'checkInLogRow' AND label == %@", before)).firstMatch
        XCTAssertTrue(restored.waitForExistence(timeout: 2), "Undo did not restore the time")
    }

    @MainActor
    func testSwipingALogRowOpensTheTimeSheet() {
        let row = openDetailWithOneCheckIn()
        row.swipeLeft()
        app.buttons["moveCheckInTime"].tap()
        XCTAssertTrue(app.buttons["saveCheckInTime"].waitForExistence(timeout: 2), "Time sheet not shown")
        XCTAssertTrue(app.buttons["checkInDateRow"].exists)
        XCTAssertTrue(app.buttons["checkInTimeRow"].exists)
        app.buttons["取消"].tap()
        XCTAssertTrue(app.buttons["saveCheckInTime"].waitForNonExistence(timeout: 2), "Cancel did not close the sheet")
        XCTAssertFalse(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH '已改到'")).firstMatch.exists, "Cancel should not move")
    }

    @MainActor
    func testATimeLaterThanNowIsFlaggedAndCannotBeSaved() throws {
        let hour = Calendar.current.component(.hour, from: .now)
        try XCTSkipIf(hour == 23, "No later hour today")
        _ = openDetailWithOneCheckIn()
        openClockWheel().adjust(toPickerWheelValue: String(format: "%02d", hour + 1))

        let problem = app.staticTexts["checkInTimeProblem"]
        wait(for: [expectation(for: NSPredicate(format: "label BEGINSWITH '晚于现在'"), evaluatedWith: problem)], timeout: 3)
        XCTAssertFalse(app.buttons["saveCheckInTime"].isEnabled, "Save should be disabled")
    }

    @MainActor
    func testNewGoalTakesAnIcon() {
        openGoals()
        app.buttons["addGoal"].tap()
        let name = app.textFields["goalNameField"]
        XCTAssertTrue(name.waitForExistence(timeout: 2))
        waitForKeyboardFocus(name)
        name.typeText("跑步")
        // Required fields come first, on the first screen.
        let target = app.textFields["goalTargetField"]
        // The form only builds rows near the screen, so a field far below would not exist yet.
        XCTAssertTrue(target.exists, "Total should be on the first screen")
        target.tap()
        target.typeText("100")
        // The icon follows below; goals have no color to pick (palette EXPERIENCE.md).
        app.collectionViews.firstMatch.swipeUp()
        let icon = app.buttons["goalIcon.1"]
        XCTAssertTrue(icon.waitForExistence(timeout: 2))
        icon.tap()
        XCTAssertTrue(icon.isSelected)
        XCTAssertFalse(app.buttons["goalColor.sky"].exists)
        app.buttons["createGoal"].tap()
        XCTAssertTrue(goal("🏃 跑步").waitForExistence(timeout: 3), "Tile label should start with the icon")
    }

    /// The type cards sit inside their form row with room to spare, so the row's rounded
    /// clip never cuts their border or corners.
    @MainActor
    func testTypeCardsAreNotClippedByTheirFormRow() {
        openGoals()
        app.buttons["addGoal"].tap()
        let counter = app.buttons["goalType.counter"]
        let checklist = app.buttons["goalType.checklist"]
        XCTAssertTrue(counter.waitForExistence(timeout: 2))
        let row = app.cells.containing(.button, identifier: "goalType.counter").firstMatch
        XCTAssertTrue(row.exists, "Type cards should sit in a form row")
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.lifetime = .keepAlways
        add(shot)
        let inset: CGFloat = 4
        XCTAssertGreaterThanOrEqual(counter.frame.minX - row.frame.minX, inset, "Left card touches the row edge: card \(counter.frame), row \(row.frame)")
        XCTAssertGreaterThanOrEqual(row.frame.maxX - checklist.frame.maxX, inset, "Right card touches the row edge: card \(checklist.frame), row \(row.frame)")
        XCTAssertGreaterThanOrEqual(counter.frame.minY - row.frame.minY, inset, "Cards touch the row top: card \(counter.frame), row \(row.frame)")
        XCTAssertGreaterThanOrEqual(row.frame.maxY - counter.frame.maxY, inset, "Cards touch the row bottom: card \(counter.frame), row \(row.frame)")
    }

    @MainActor
    func testCheckInFromListShowsUndoToast() {
        openGoals()
        createCounterGoal("读书", target: "10")
        app.buttons["quickCheckIn"].firstMatch.tap()
        waitForValue(goal("读书"), "已完成 1，目标 10")
        XCTAssertTrue(app.staticTexts["已打卡 读书 +1"].waitForExistence(timeout: 2), "Check-in toast not shown")

        // Undo takes the check-in back together with its generated task.
        app.buttons["undo"].tap()
        waitForValue(goal("读书"), "已完成 0，目标 10")
        app.tabBars.buttons["任务"].tap()
        XCTAssertFalse(app.buttons["completedHeader"].waitForExistence(timeout: 1))
    }

    @MainActor
    func testFinishingChecklistGoalAddsTaskAndUncheckingReopensIt() {
        openGoals()
        app.buttons["addGoal"].tap()
        let name = app.textFields["goalNameField"]
        XCTAssertTrue(name.waitForExistence(timeout: 2))
        waitForKeyboardFocus(name)
        name.typeText("装修")
        app.buttons["goalType.checklist"].tap()
        app.buttons["createGoal"].tap()

        // A new checklist goal opens straight into its detail.
        let field = app.textFields["subtaskAddField"]
        XCTAssertTrue(field.waitForExistence(timeout: 3), "Checklist detail did not open")
        field.tap()
        // One item per call: Return drops focus for a moment, and keys typed then are lost.
        field.typeText("刷墙\n")
        waitForKeyboardFocus(field)
        field.typeText("铺地板\n")
        XCTAssertEqual(app.buttons.matching(identifier: "subtaskCheckbox").count, 2, "Both items should be added")
        let unchecked = app.buttons.matching(NSPredicate(format: "identifier == 'subtaskCheckbox' AND label == '标记为完成'"))
        XCTAssertTrue(unchecked.firstMatch.waitForExistence(timeout: 2))
        unchecked.firstMatch.tap()
        XCTAssertFalse(app.buttons["completeGoalBanner"].exists, "Banner shown before all items are checked")
        unchecked.firstMatch.tap()

        let banner = app.buttons["completeGoalBanner"]
        XCTAssertTrue(banner.waitForExistence(timeout: 2), "Completion banner not shown")
        banner.tap()
        XCTAssertTrue(app.staticTexts["目标已完成"].waitForExistence(timeout: 2))
        XCTAssertFalse(field.exists, "Items stay editable after finishing")

        // Finishing added a completed task named after the goal.
        app.tabBars.buttons["任务"].tap()
        let header = app.buttons["completedHeader"]
        XCTAssertTrue(header.waitForExistence(timeout: 2))
        header.tap()
        let generated = app.cells.containing(.button, identifier: "completedTaskRow")
            .containing(NSPredicate(format: "label == '装修'")).firstMatch
        XCTAssertTrue(generated.waitForExistence(timeout: 2))
        generated.buttons["taskCheckbox"].tap()
        XCTAssertTrue(app.staticTexts["目标已恢复为进行中"].waitForExistence(timeout: 2))

        app.tabBars.buttons["目标进度"].tap()
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(goal("装修").waitForExistence(timeout: 2))
        XCTAssertEqual((goal("装修").value as? String)?.hasPrefix("已完成 2 项，目标 2 项，"), true)
    }

    private func goalMenu(_ item: String) {
        app.buttons["goalMenu"].tap()
        let button = app.buttons[item]
        XCTAssertTrue(button.waitForExistence(timeout: 2), "Menu item \(item) not found")
        button.tap()
    }

    @MainActor
    func testGoalMenuRenamesFinishesAndReopens() {
        openGoals()
        createCounterGoal("读书", target: "50")
        goal("读书").tap()
        XCTAssertTrue(app.buttons["dockCheckIn"].waitForExistence(timeout: 2))

        // The edit panel writes the name as it is typed; "完成" closes it.
        app.buttons["goalMenu"].tap()
        let nameField = app.textFields["goalPanelName"]
        XCTAssertTrue(nameField.waitForExistence(timeout: 2), "Edit panel did not open")
        nameField.coordinate(withNormalizedOffset: CGVector(dx: 0.98, dy: 0.5)).tap()
        waitForKeyboardFocus(nameField)
        nameField.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 4) + "阅读")
        app.buttons["panelDone"].tap()
        XCTAssertTrue(app.navigationBars["阅读"].waitForExistence(timeout: 2))
        XCTAssertFalse(nameField.waitForExistence(timeout: 1), "Edit panel did not close")

        goalMenu("完成目标")
        XCTAssertTrue(app.staticTexts["目标已完成"].waitForExistence(timeout: 2))
        XCTAssertFalse(app.buttons["dockCheckIn"].exists, "Finished goals cannot check in")

        goalMenu("恢复为进行中")
        XCTAssertTrue(app.buttons["dockCheckIn"].waitForExistence(timeout: 2))
    }

    @MainActor
    func testDockChecksInAndPanelKeepsTotalWhenInvalid() {
        openGoals()
        createCounterGoal("俯卧撑", target: "30")
        goal("俯卧撑").tap()
        let quick = app.buttons["dockQuickCheckIn"]
        XCTAssertTrue(quick.waitForExistence(timeout: 2))
        quick.tap()
        waitForValue(app.descendants(matching: .any)["goalHero"], "已完成 1，目标 30")

        // An invalid total is not written; closing keeps the previous one.
        app.buttons["goalMenu"].tap()
        let targetField = app.textFields["goalPanelTarget"]
        XCTAssertTrue(targetField.waitForExistence(timeout: 2))
        targetField.coordinate(withNormalizedOffset: CGVector(dx: 0.98, dy: 0.5)).tap()
        waitForKeyboardFocus(targetField)
        targetField.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 3) + "0")
        app.buttons["panelDone"].tap()
        waitForValue(app.descendants(matching: .any)["goalHero"], "已完成 1，目标 30")

        app.buttons["goalMenu"].tap()
        XCTAssertTrue(targetField.waitForExistence(timeout: 2))
        targetField.coordinate(withNormalizedOffset: CGVector(dx: 0.98, dy: 0.5)).tap()
        waitForKeyboardFocus(targetField)
        targetField.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 3) + "50")
        app.buttons["panelDone"].tap()
        waitForValue(app.descendants(matching: .any)["goalHero"], "已完成 1，目标 50")
    }

    @MainActor
    func testGeneratedTaskOpensGoalAndDeletingGoalKeepsTheTask() {
        openGoals()
        createCounterGoal("跳绳", target: "100")
        checkIn("20", expectingDefault: "1")

        app.tabBars.buttons["任务"].tap()
        let header = app.buttons["completedHeader"]
        XCTAssertTrue(header.waitForExistence(timeout: 2))
        header.tap()
        let row = app.buttons.matching(NSPredicate(format: "identifier == 'completedTaskRow' AND label == '跳绳 +20'")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 2))

        // A generated task opens its goal instead of the task editor.
        row.tap()
        XCTAssertTrue(app.descendants(matching: .any)["goalHero"].waitForExistence(timeout: 2), "Goal detail did not open")
        XCTAssertFalse(app.descendants(matching: .any)["editPanel"].exists)

        goalMenu("删除目标")
        XCTAssertTrue(app.staticTexts["已删除目标"].waitForExistence(timeout: 2))
        // The task stays as a plain completed task.
        XCTAssertTrue(row.waitForExistence(timeout: 2))

        app.tabBars.buttons["目标进度"].tap()
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "identifier == 'goalsHero' AND label CONTAINS '还没有目标'")).firstMatch.waitForExistence(timeout: 2))
        XCTAssertFalse(app.staticTexts["已删除目标"].exists)
    }
}
