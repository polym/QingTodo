import Foundation
import Testing
@testable import QingCore

struct LeaveHintTests {
    var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        return c
    }

    /// Sunday 2026-11-15 20:00 Shanghai.
    var now: Date { day(15, hour: 20) }

    func day(_ d: Int, hour: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 11, day: d, hour: hour))!
    }

    func hint(_ page: TaskPage, _ due: Date?) -> String? {
        LeaveHint.message(page: page, newDueDate: due, now: now, calendar: calendar)
    }

    @Test func inboxTaskGivenADateSaysWhereItWent() {
        #expect(hint(.inbox, day(15)) == "已安排到今天")
        #expect(hint(.inbox, day(10)) == "已安排到今天")
        #expect(hint(.inbox, day(16)) == "已安排到明天")
        #expect(hint(.inbox, day(17)) == "已安排到 11月17日 周二，在日历中查看")
    }

    @Test func inboxTaskWithoutDateStays() {
        #expect(hint(.inbox, nil) == nil)
    }

    @Test func taskCenterTaskLeavesOnlyWhenUndatedOrLaterThanTomorrow() {
        #expect(hint(.taskCenter, day(15)) == nil)
        #expect(hint(.taskCenter, day(10)) == nil)
        #expect(hint(.taskCenter, day(16, hour: 23)) == nil)
        #expect(hint(.taskCenter, nil) == "已移到收集箱")
        #expect(hint(.taskCenter, day(20)) == "已安排到 11月20日 周五，在日历中查看")
    }
}

struct LeaveHintAfterEditTests {
    var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        return c
    }

    func day(_ d: Int, hour: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 11, day: d, hour: hour))!
    }

    var now: Date { day(15, hour: 20) }

    func hint(_ page: TaskPage, _ from: Date?, _ to: Date?) -> String? {
        LeaveHint.afterEdit(page: page, from: from, to: to, now: now, calendar: calendar)
    }

    @Test func noHintWhenTheDayDidNotChange() {
        #expect(hint(.inbox, nil, nil) == nil)
        #expect(hint(.taskCenter, day(15), day(15, hour: 9)) == nil)
    }

    @Test func hintWhenTheEditMovedTheTaskOffThePage() {
        #expect(hint(.inbox, nil, day(16)) == "已安排到明天")
        #expect(hint(.taskCenter, day(15), nil) == "已移到收集箱")
        #expect(hint(.taskCenter, day(15), day(20)) == "已安排到 11月20日 周五，在日历中查看")
    }

    @Test func noHintWhenTheTaskStaysOnThePage() {
        #expect(hint(.taskCenter, day(15), day(16)) == nil)
    }
}

/// Hints after editing a task's due date from the Calendar tab (calendar EXPERIENCE.md,
/// Voice and Tone): where it went, always with undo, never "在日历中查看".
struct CalendarLeaveHintTests {
    var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        return c
    }

    /// Friday 2026-11-27 13:00 Shanghai.
    var now: Date { day(27, hour: 13) }

    func day(_ d: Int, month: Int = 11, hour: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: month, day: d, hour: hour))!
    }

    func hint(_ old: Date?, _ new: Date?) -> String? {
        CalendarLeaveHint.message(from: old, to: new, now: now, calendar: calendar)
    }

    @Test func movedToAnotherFutureDay() {
        #expect(hint(day(3, month: 12), day(4, month: 12)) == "已安排到 12月4日 周五")
    }

    @Test func movedToToday() {
        #expect(hint(day(3, month: 12), day(27, hour: 9)) == "已安排到今天")
    }

    @Test func movedIntoThePastIsOverdue() {
        #expect(hint(day(3, month: 12), day(20)) == "已安排到 11月20日 周五，已逾期")
    }

    @Test func clearedGoesToInbox() {
        #expect(hint(day(3, month: 12), nil) == "已移到收集箱")
    }

    @Test func sameDayOrStillUndatedSaysNothing() {
        #expect(hint(day(3, month: 12), day(3, month: 12, hour: 18)) == nil)
        #expect(hint(nil, nil) == nil)
    }
}
