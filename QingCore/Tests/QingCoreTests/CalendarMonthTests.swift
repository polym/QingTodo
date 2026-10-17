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

    @Test func shiftingMonths() {
        #expect(CalendarMonth.month(byAdding: 1, to: day(10, 31), calendar: calendar) == day(11, 1))
        #expect(CalendarMonth.month(byAdding: -1, to: day(10, 17), calendar: calendar) == day(9, 1))
    }
}

struct CalendarDayTests {
    var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        return c
    }

    func day(_ d: Int, hour: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 10, day: d, hour: hour))!
    }

    var now: Date { day(17, hour: 15) }

    func task(due: Date?, _ status: TaskStatus = .open, order: Int = 0) -> FakeTask {
        let t = FakeTask(status, sortOrder: order)
        t.dueDate = due
        return t
    }

    @Test func tasksOnDayAreOpenFirstThenCompleted() {
        let done = task(due: day(17, hour: 8), .completed, order: 0)
        let b = task(due: day(17, hour: 20), order: 2)
        let a = task(due: day(17), order: 1)
        let otherDay = task(due: day(18), order: 3)
        let wontDo = task(due: day(17), .wontDo)
        let trashed = task(due: day(17))
        trashed.deletedAt = now
        let result = CalendarDay.tasks(on: day(17), from: [done, b, a, otherDay, wontDo, trashed], calendar: calendar)
        #expect(result.open.map(\.sortOrder) == [1, 2])
        #expect(result.completed.count == 1)
    }

    @Test func markerIsNoneWithoutTasks() {
        #expect(CalendarDay.marker(for: day(17), tasks: [task(due: day(18))], now: now, calendar: calendar) == .none)
    }

    @Test func markerIsNormalForUpcomingOrCompleted() {
        #expect(CalendarDay.marker(for: day(20), tasks: [task(due: day(20))], now: now, calendar: calendar) == .normal)
        #expect(CalendarDay.marker(for: day(10), tasks: [task(due: day(10), .completed)], now: now, calendar: calendar) == .normal)
    }

    @Test func markerIsOverdueForOpenTaskOnPastDay() {
        #expect(CalendarDay.marker(for: day(10), tasks: [task(due: day(10))], now: now, calendar: calendar) == .overdue)
    }

    @Test func todayIsNeverOverdue() {
        #expect(CalendarDay.marker(for: day(17), tasks: [task(due: day(17))], now: now, calendar: calendar) == .normal)
    }

    @Test func markersForMonthIndexByDay() {
        let markers = CalendarDay.markers(
            in: [day(10), day(20), day(21)],
            tasks: [task(due: day(10)), task(due: day(20, hour: 9))],
            now: now,
            calendar: calendar
        )
        #expect(markers[day(10)] == .overdue)
        #expect(markers[day(20)] == .normal)
        #expect(markers[day(21)] == nil)
    }
}
