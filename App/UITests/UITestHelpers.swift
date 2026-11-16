import XCTest

extension XCTestCase {
    /// Typing into a sheet's field before it takes keyboard focus loses the text.
    func waitForKeyboardFocus(_ field: XCUIElement, timeout: TimeInterval = 3) {
        let focused = expectation(for: NSPredicate(format: "hasKeyboardFocus == true"), evaluatedWith: field)
        wait(for: [focused], timeout: timeout)
    }
}
