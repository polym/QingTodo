import Testing
@testable import QingCore

struct AppSettingsTests {
    @Test func appearanceDefaultsToSystem() {
        #expect(AppearanceMode(storedValue: "") == .system)
        #expect(AppearanceMode(storedValue: "bogus") == .system)
        #expect(AppearanceMode(storedValue: "dark") == .dark)
    }

    @Test func focusMinutesAreClamped() {
        #expect(FocusLimits.clamp(0, for: .focus) == FocusLimits.range(for: .focus).lowerBound)
        #expect(FocusLimits.clamp(500, for: .focus) == FocusLimits.range(for: .focus).upperBound)
        #expect(FocusLimits.clamp(25, for: .focus) == 25)
        #expect(FocusLimits.range(for: .shortBreak).contains(5))
        #expect(FocusLimits.range(for: .longBreak).contains(15))
    }

    @Test func onlySundayOrMondayAreWeekStarts() {
        #expect(WeekStart.allCases.map(\.rawValue) == [2, 1])
        #expect(WeekStart(storedValue: 7) == .monday)
    }
}
