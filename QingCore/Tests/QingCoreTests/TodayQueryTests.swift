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

    // MARK: Task center

    func center(_ tasks: [FakeTask], include: ((FakeTask) -> Bool)? = nil) -> TaskCenterGroups<FakeTask> {
        if let include {
            return TodayQuery.taskCenter(tasks, now: now, calendar: calendar, include: include)
        }
        return TodayQuery.taskCenter(tasks, now: now, calendar: calendar)
    }

    @Test func taskCenterTodayPutsOverdueFirst() {
        let today = task(due: at(17, hour: 9))
        let overdue = task(due: at(15))
        let groups = center([today, overdue])
        #expect(groups.today.map(ObjectIdentifier.init) == [overdue, today].map(ObjectIdentifier.init))
        #expect(groups.isOverdue(overdue))
        #expect(!groups.isOverdue(today))
    }

    @Test func tomorrowHoldsTasksDueOrStartingTomorrow() {
        let due = task(due: at(18, hour: 20))
        let start = task(start: at(18), due: at(25))
        let later = task(due: at(19))
        let groups = center([due, start, later])
        #expect(Set(groups.tomorrow.map(ObjectIdentifier.init)) == Set([due, start].map(ObjectIdentifier.init)))
        #expect(groups.today.isEmpty)
    }

    @Test func taskInTodayIsNotAlsoInTomorrow() {
        let t = task(start: at(16), due: at(18))
        let groups = center([t])
        #expect(groups.today.count == 1)
        #expect(groups.tomorrow.isEmpty)
    }

    @Test func tomorrowIsSortedByDueThenManualOrder() {
        let b = task(start: at(18), sortOrder: 0)
        let a = task(due: at(18, hour: 9), sortOrder: 5)
        #expect(center([b, a]).tomorrow.map(ObjectIdentifier.init) == [a, b].map(ObjectIdentifier.init))
    }

    @Test func completedTodayIgnoresDatesAndIsNewestFirst() {
        let undated = task(.completed)
        undated.completedAt = at(17, hour: 8)
        let oldDue = task(due: at(3), .completed)
        oldDue.completedAt = at(17, hour: 10)
        let yesterday = task(due: at(17), .completed)
        yesterday.completedAt = at(16, hour: 23)
        let deleted = task(.completed)
        deleted.completedAt = at(17, hour: 9)
        deleted.deletedAt = at(17, hour: 9)
        let groups = center([undated, oldDue, yesterday, deleted])
        #expect(groups.completedToday.map(ObjectIdentifier.init) == [oldDue, undated].map(ObjectIdentifier.init))
    }

    @Test func openGroupsSkipCompletedUnlessIncluded() {
        let done = task(due: at(17), .completed)
        done.completedAt = at(17, hour: 9)
        #expect(center([done]).today.isEmpty)
        let fading = center([done]) { _ in true }
        #expect(fading.today.count == 1)
    }

    @Test func taskCenterIsEmptyOnlyWhenAllGroupsAre() {
        #expect(center([]).isEmpty)
        let done = task(.completed)
        done.completedAt = at(17, hour: 9)
        #expect(!center([done]).isEmpty)
    }

    @Test func taskCenterExcludesGoalsThemselves() {
        let goal = task(.completed)
        goal.isGoal = true
        goal.completedAt = at(17, hour: 9)
        let generated = task(due: at(17), .completed)
        generated.completedAt = at(17, hour: 9)
        let groups = center([goal, generated])
        #expect(groups.completedToday.map(ObjectIdentifier.init) == [ObjectIdentifier(generated)])
    }
}
