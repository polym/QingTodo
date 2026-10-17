import Foundation
import Testing
@testable import QingCore

struct HabitDayTests {
    var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        return c
    }

    @Test func keyIsLocalDate() {
        let lateNight = calendar.date(from: DateComponents(year: 2026, month: 3, day: 7, hour: 23, minute: 59))!
        #expect(HabitDay.key(for: lateNight, calendar: calendar) == "2026-03-07")
    }

    @Test func keyRoundTripsToStartOfDay() {
        let date = HabitDay.date(from: "2026-10-17", calendar: calendar)
        #expect(date == calendar.date(from: DateComponents(year: 2026, month: 10, day: 17)))
    }

    @Test func malformedKeyIsRejected() {
        #expect(HabitDay.date(from: "2026-13-40", calendar: calendar) == nil)
        #expect(HabitDay.date(from: "nope", calendar: calendar) == nil)
    }
}

struct HabitStreakTests {
    var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        return c
    }

    var today: Date { calendar.date(from: DateComponents(year: 2026, month: 10, day: 17, hour: 15))! }

    func keys(_ days: Int...) -> Set<String> {
        Set(days.map { String(format: "2026-10-%02d", $0) })
    }

    @Test func currentCountsBackFromToday() {
        #expect(HabitStreak.current(keys(15, 16, 17), today: today, calendar: calendar) == 3)
    }

    @Test func uncheckedTodayDoesNotBreakStreak() {
        #expect(HabitStreak.current(keys(14, 15, 16), today: today, calendar: calendar) == 3)
    }

    @Test func missingYesterdayBreaksStreak() {
        #expect(HabitStreak.current(keys(13, 14, 15), today: today, calendar: calendar) == 0)
        #expect(HabitStreak.current(keys(15, 17), today: today, calendar: calendar) == 1)
    }

    @Test func noCheckInsIsZero() {
        #expect(HabitStreak.current([], today: today, calendar: calendar) == 0)
        #expect(HabitStreak.longest([], calendar: calendar) == 0)
    }

    @Test func longestFindsBestRun() {
        #expect(HabitStreak.longest(keys(1, 2, 3, 5, 6, 10, 11, 12, 13), calendar: calendar) == 4)
    }

    @Test func longestSpansMonthBoundary() {
        let set: Set<String> = ["2026-09-29", "2026-09-30", "2026-10-01"]
        #expect(HabitStreak.longest(set, calendar: calendar) == 3)
    }

    @Test func monthCountOnlyCountsThatMonth() {
        let set: Set<String> = ["2026-09-30", "2026-10-01", "2026-10-17", "2026-11-01"]
        #expect(HabitStreak.count(set, inMonthOf: today, calendar: calendar) == 2)
    }
}

struct HabitRulesTests {
    var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        return c
    }

    var today: Date { calendar.date(from: DateComponents(year: 2026, month: 10, day: 17, hour: 15))! }

    @Test func todayAndPastCanBeToggled() {
        #expect(HabitRules.canToggle(today, today: today, calendar: calendar))
        #expect(HabitRules.canToggle(calendar.date(byAdding: .day, value: -30, to: today)!, today: today, calendar: calendar))
    }

    @Test func futureCannotBeToggled() {
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: today))!
        #expect(!HabitRules.canToggle(tomorrow, today: today, calendar: calendar))
    }

    @Test(arguments: ["", "  ", "\n"])
    func blankNameIsRejected(_ input: String) {
        #expect(HabitRules.name(from: input) == nil)
    }

    @Test func nameIsTrimmed() {
        #expect(HabitRules.name(from: "  早起 ") == "早起")
    }
}
