import Testing
@testable import QingCore

struct AppTabTests {
    @Test func tabsAreInDisplayOrder() {
        #expect(AppTab.allCases == [.tasks, .calendar, .focus, .habits, .more])
    }

    @Test func tasksIsInitialTab() {
        #expect(AppTab.initial == .tasks)
    }
}
