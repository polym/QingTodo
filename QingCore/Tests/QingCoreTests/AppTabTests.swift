import Testing
@testable import QingCore

struct AppTabTests {
    @Test func tabsAreInDisplayOrder() {
        #expect(AppTab.allCases == [.calendar, .tasks, .goals, .ideas])
    }

    @Test func tasksIsInitialTab() {
        #expect(AppTab.initial == .tasks)
    }
}
