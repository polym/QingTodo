import Foundation
import Testing
@testable import QingCore

struct TodayQueryTests {
    var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        return c
    }

    /// 2026-10-17 15:30 Shanghai.
    var now: Date { at(17, hour: 15, minute: 30) }

    func at(_ day: Int, hour: Int = 0, minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 10, day: day, hour: hour, minute: minute))!
    }

    func task(start: Date? = nil, due: Date? = nil, _ status: TaskStatus = .open, sortOrder: Int = 0) -> FakeTask {
        let t = FakeTask(status, sortOrder: sortOrder)
        t.startDate = start
        t.dueDate = due
        return t
    }

    func bucket(_ t: FakeTask) -> TodayBucket? {
        TodayQuery.bucket(of: t, now: now, calendar: calendar)
    }

    @Test func dueBeforeTodayIsOverdue() {
        #expect(bucket(task(due: at(16, hour: 23, minute: 59))) == .overdue)
    }

    @Test func dueAnytimeTodayIsToday() {
        #expect(bucket(task(due: at(17))) == .today)
        #expect(bucket(task(due: at(17, hour: 23, minute: 59))) == .today)
        // Earlier today but already past still counts as today, not overdue.
        #expect(bucket(task(due: at(17, hour: 9))) == .today)
    }

    @Test func dueTomorrowIsNotInToday() {
        #expect(bucket(task(due: at(18))) == nil)
    }

    @Test func startedOnOrBeforeTodayIsToday() {
        #expect(bucket(task(start: at(17))) == .today)
        #expect(bucket(task(start: at(10), due: at(20))) == .today)
    }

    @Test func startingTomorrowIsNotInToday() {
        #expect(bucket(task(start: at(18))) == nil)
    }

    @Test func overdueWinsOverStartDate() {
        #expect(bucket(task(start: at(10), due: at(15))) == .overdue)
    }

    @Test func undatedTaskIsNotInToday() {
        #expect(bucket(task()) == nil)
    }

    @Test func groupsOnlyIncludeActiveOpenTasks() {
        let open = task(due: at(17))
        let done = task(due: at(17), .completed)
        let wontDo = task(due: at(15), .wontDo)
        let trashed = task(due: at(17))
        trashed.deletedAt = now
        let groups = TodayQuery.groups([open, done, wontDo, trashed], now: now, calendar: calendar)
        #expect(groups.overdue.isEmpty)
        #expect(groups.today.count == 1)
        #expect(groups.count == 1)
    }

    @Test func overdueIsSortedOldestFirst() {
        let a = task(due: at(15))
        let b = task(due: at(10))
        let groups = TodayQuery.groups([a, b], now: now, calendar: calendar)
        #expect(groups.overdue.map(\.dueDate) == [at(10), at(15)])
    }

    @Test func todayIsSortedByDueThenManualOrder() {
        let startedOnly = task(start: at(10), sortOrder: 0)
        let dueLate = task(due: at(17, hour: 20), sortOrder: 1)
        let dueEarly = task(due: at(17, hour: 9), sortOrder: 2)
        let groups = TodayQuery.groups([startedOnly, dueLate, dueEarly], now: now, calendar: calendar)
        #expect(groups.today.map(\.sortOrder) == [2, 1, 0])
    }

    @Test func countIncludesOverdueAndToday() {
        let groups = TodayQuery.groups([task(due: at(10)), task(due: at(17)), task(due: at(20))], now: now, calendar: calendar)
        #expect(groups.count == 2)
    }

    @Test func customIncludeKeepsFadingTasks() {
        let done = task(due: at(17), .completed)
        let groups = TodayQuery.groups([done], now: now, calendar: calendar) { _ in true }
        #expect(groups.today.count == 1)
    }

    @Test func crossingMidnightMovesTodayToOverdue() {
        let t = task(due: at(17, hour: 12))
        let tomorrow = at(18, hour: 0, minute: 1)
        #expect(TodayQuery.bucket(of: t, now: tomorrow, calendar: calendar) == .overdue)
    }
}
