import Foundation
import Testing
@testable import QingCore

struct CalendarReviewTests {
    var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        return c
    }

    func at(_ d: Int, _ hour: Int = 0, _ minute: Int = 0, second: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 11, day: d, hour: hour, minute: minute, second: second))!
    }

    func done(_ date: Date, order: Int = 0) -> FakeTask {
        let t = FakeTask(.completed, sortOrder: order)
        t.completedAt = date
        return t
    }

    @Test func placesTasksOnCompletionDayNotDueDay() {
        let task = done(at(15, 9))
        task.dueDate = at(10)
        #expect(CalendarReview.completed(on: at(15), from: [task], calendar: calendar).count == 1)
        #expect(CalendarReview.completed(on: at(10), from: [task], calendar: calendar).isEmpty)
    }

    @Test func leavesOutOpenWontDoDeletedAndGoals() {
        let open = FakeTask(.open)
        open.completedAt = at(15, 9)
        let wontDo = FakeTask(.wontDo)
        wontDo.completedAt = at(15, 9)
        let trashed = done(at(15, 9))
        trashed.deletedAt = at(15, 10)
        let goal = done(at(15, 9))
        goal.isGoal = true
        let kept = done(at(15, 9))
        let result = CalendarReview.completed(on: at(15), from: [open, wontDo, trashed, goal, kept], calendar: calendar)
        #expect(result.count == 1)
        #expect(result.first === kept)
    }

    @Test func sortsEarliestFirst() {
        let late = done(at(15, 21), order: 0)
        let early = done(at(15, 6, 40), order: 1)
        let result = CalendarReview.completed(on: at(15), from: [late, early], calendar: calendar)
        #expect(result.map(\.sortOrder) == [1, 0])
    }

    @Test func midnightBelongsToTheNewDay() {
        let beforeMidnight = done(at(15, 23, 59, second: 59))
        let atMidnight = done(at(16, 0, 0))
        let counts = CalendarReview.counts(from: [beforeMidnight, atMidnight], calendar: calendar)
        #expect(counts[at(15)] == 1)
        #expect(counts[at(16)] == 1)
    }

    @Test func countsOmitEmptyDays() {
        let counts = CalendarReview.counts(from: [done(at(12, 8)), done(at(12, 14)), done(at(13, 9))], calendar: calendar)
        #expect(counts == [at(12): 2, at(13): 1])
    }

    @Test(arguments: [(0, HeatLevel.none), (1, .low), (2, .low), (3, .medium), (4, .medium), (5, .high), (7, .high), (8, .top), (30, .top)])
    func heatLevelThresholds(count: Int, level: HeatLevel) {
        #expect(HeatLevel(count: count) == level)
    }

    @Test func dueOpenCountUsesDueDateOnly() {
        let due = FakeTask(.open)
        due.dueDate = at(15, 18)
        let startedOnly = FakeTask(.open)
        startedOnly.startDate = at(15)
        let doneTask = done(at(15, 9))
        doneTask.dueDate = at(15)
        let trashed = FakeTask(.open, deletedAt: at(14))
        trashed.dueDate = at(15)
        let goal = FakeTask(.open)
        goal.isGoal = true
        goal.dueDate = at(15)
        let otherDay = FakeTask(.open)
        otherDay.dueDate = at(16)
        #expect(CalendarReview.dueOpenCount(on: at(15), from: [due, startedOnly, doneTask, trashed, goal, otherDay], calendar: calendar) == 1)
    }

    func planned(_ title: String, due: Date, priority: TaskPriority = .none, order: Int = 0) -> FakeTask {
        let t = FakeTask(.open, sortOrder: order)
        t.title = title
        t.dueDate = due
        t.priority = priority
        return t
    }

    @Test func plannedListsOpenTasksDueOnAFutureDayByPriorityThenOrder() {
        let today = at(15)
        let low = planned("低", due: at(18, 9), priority: .low, order: 0)
        let high = planned("高", due: at(18), priority: .high, order: 5)
        let plainFirst = planned("先", due: at(18), order: 1)
        let plainSecond = planned("后", due: at(18), order: 2)
        let result = CalendarReview.planned(on: at(18), from: [plainSecond, low, plainFirst, high], today: today, calendar: calendar)
        #expect(result.map(\.title) == ["高", "低", "先", "后"])
    }

    @Test func plannedIsEmptyForTodayAndPastDays() {
        let today = at(15)
        let dueToday = planned("今天", due: at(15, 18))
        let overdue = planned("过去", due: at(12))
        let tasks = [dueToday, overdue]
        #expect(CalendarReview.planned(on: at(15), from: tasks, today: today, calendar: calendar).isEmpty)
        #expect(CalendarReview.planned(on: at(12), from: tasks, today: today, calendar: calendar).isEmpty)
    }

    @Test func plannedLeavesOutDoneDeletedAndGoals() {
        let today = at(15)
        let doneTask = done(at(15, 9))
        doneTask.dueDate = at(18)
        let trashed = planned("删", due: at(18))
        trashed.deletedAt = at(15)
        let goal = planned("目标", due: at(18))
        goal.isGoal = true
        let kept = planned("留", due: at(18))
        let result = CalendarReview.planned(on: at(18), from: [doneTask, trashed, goal, kept], today: today, calendar: calendar)
        #expect(result.map(\.title) == ["留"])
    }

    @Test func plannedCountsMarkOnlyFutureDays() {
        let today = at(15)
        let tasks = [
            planned("a", due: at(18, 9)), planned("b", due: at(18, 20)), planned("c", due: at(20)),
            planned("今天", due: at(15)), planned("过去", due: at(10)),
        ]
        let counts = CalendarReview.plannedCounts(from: tasks, today: today, calendar: calendar)
        #expect(counts == [at(18): 2, at(20): 1])
    }

    @Test func summaryOrdersByCountThenListOrderThenInboxWithGoalsLast() {
        let groups: [SummaryGroup] = [
            .goals, .goals, .goals,
            .inbox,
            .list(name: "生活", order: 2), .list(name: "生活", order: 2),
            .list(name: "工作", order: 1),
        ]
        let items = CalendarReview.summary(groups) { $0 }
        #expect(items.map(\.group.title) == ["生活", "工作", "收集箱", "目标打卡"])
        #expect(items.map(\.count) == [2, 1, 1, 3])
    }

    @Test func repeatedMinuteHidesTimeLabel() {
        let shown = CalendarReview.timeLabelsShown(
            for: [at(12, 14, 0, second: 5), at(12, 14, 0, second: 40), at(12, 22, 5), at(12, 22, 6)],
            calendar: calendar
        )
        #expect(shown == [true, false, true, true])
    }

    @Test func monthRangeStartsAtEarliestCompletionAndRunsAYearAhead() {
        let months = CalendarReview.monthRange(earliest: calendar.date(from: DateComponents(year: 2026, month: 8, day: 20))!, now: at(15), calendar: calendar)
        #expect(months.first == calendar.date(from: DateComponents(year: 2026, month: 8, day: 1)))
        #expect(months.last == calendar.date(from: DateComponents(year: 2027, month: 11, day: 1)))
        #expect(months.count == 16)
    }

    @Test func monthRangeWithoutHistoryStartsThisMonth() {
        let months = CalendarReview.monthRange(earliest: nil, now: at(15), calendar: calendar)
        #expect(months.first == at(1))
        #expect(months.count == 13)
    }
}
