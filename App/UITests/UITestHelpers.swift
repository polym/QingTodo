import XCTest

extension XCTestCase {
    /// Typing into a sheet's field before it takes keyboard focus loses the text.
    func waitForKeyboardFocus(_ field: XCUIElement, timeout: TimeInterval = 3) {
        let focused = expectation(for: NSPredicate(format: "hasKeyboardFocus == true"), evaluatedWith: field)
        wait(for: [focused], timeout: timeout)
    }
}

extension XCTestCase {
    /// Adds tasks with the bottom composer bar of the current Tasks page, then closes it.
    func addTasks(_ titles: [String], in app: XCUIApplication) {
        app.buttons["composer"].tap()
        let field = app.textFields["composerField"]
        XCTAssertTrue(field.waitForExistence(timeout: 3), "Composer field did not appear")
        waitForKeyboardFocus(field)
        // On a freshly created simulator the field can report focus before the keyboard is
        // ready, and the first keystrokes and taps are dropped.
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 3), "Keyboard did not appear")
        for title in titles {
            field.typeText("\(title)\n")
        }
        // Close the composer so the keyboard does not cover the list. The tap is sometimes
        // dropped by the simulator, so try again before giving up.
        let gone = NSPredicate(format: "exists == false")
        for _ in 0..<3 where field.exists {
            app.buttons["composerClose"].tap()
            if XCTWaiter.wait(for: [expectation(for: gone, evaluatedWith: field)], timeout: 2) == .completed { break }
        }
        XCTAssertFalse(field.exists, "Composer did not close")
    }
}
