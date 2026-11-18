import Foundation
import Testing
@testable import QingCore

struct CalendarMonthTests {
    var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        return c
    }

    func day(_ m: Int, _ d: Int, hour: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: m, day: d, hour: hour))!
    }

    // October 2026 starts on a Thursday and has 31 days.

    @Test func mondayFirstPadsLeadingDays() {
        let grid = CalendarMonth.grid(containing: day(10, 17), firstWeekday: 2, calendar: calendar)
        #expect(grid.prefix(3).allSatisfy { $0 == nil })
        #expect(grid[3] == day(10, 1))
    }

    @Test func sundayFirstPadsLeadingDays() {
        let grid = CalendarMonth.grid(containing: day(10, 17), firstWeekday: 1, calendar: calendar)
        #expect(grid.prefix(4).allSatisfy { $0 == nil })
        #expect(grid[4] == day(10, 1))
    }

    @Test func gridIsWholeWeeksAndContainsEveryDay() {
        let grid = CalendarMonth.grid(containing: day(10, 17), firstWeekday: 2, calendar: calendar)
        #expect(grid.count % 7 == 0)
        #expect(grid.compactMap { $0 }.count == 31)
        #expect(grid.compactMap { $0 }.last == day(10, 31))
    }

    @Test func weekdaySymbolsFollowFirstWeekday() {
        #expect(CalendarMonth.weekdaySymbols(firstWeekday: 2, calendar: calendar).first == calendar.veryShortStandaloneWeekdaySymbols[1])
        #expect(CalendarMonth.weekdaySymbols(firstWeekday: 1, calendar: calendar).first == calendar.veryShortStandaloneWeekdaySymbols[0])
    }

    @Test func weeksAreCompleteAndIncludeNeighboringDays() {
        // October 2026 starts on a Thursday and ends on a Saturday.
        let weeks = CalendarMonth.weeks(containing: day(10, 17), firstWeekday: 2, calendar: calendar)
        #expect(weeks.count == 5)
        #expect(weeks.allSatisfy { $0.count == 7 })
        #expect(weeks.first?.first == day(9, 28))
        #expect(weeks.last?.last == day(11, 1))
    }

    @Test func weeksFollowFirstWeekday() {
        let weeks = CalendarMonth.weeks(containing: day(10, 17), firstWeekday: 1, calendar: calendar)
        #expect(weeks.first?.first == day(9, 27))
        #expect(weeks.last?.last == day(10, 31))
    }

    @Test func sixWeekMonth() {
        // November 2026 starts on a Sunday: Monday-first needs six rows.
        #expect(CalendarMonth.weeks(containing: day(11, 15), firstWeekday: 2, calendar: calendar).count == 6)
    }

    @Test func shiftingMonths() {
        #expect(CalendarMonth.month(byAdding: 1, to: day(10, 31), calendar: calendar) == day(11, 1))
        #expect(CalendarMonth.month(byAdding: -1, to: day(10, 17), calendar: calendar) == day(9, 1))
    }
}
