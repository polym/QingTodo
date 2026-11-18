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
        for title in titles {
            field.typeText("\(title)\n")
        }
        // Close the composer so the keyboard does not cover the list.
        app.buttons["composerClose"].tap()
        wait(for: [expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: field)], timeout: 3)
    }
}
