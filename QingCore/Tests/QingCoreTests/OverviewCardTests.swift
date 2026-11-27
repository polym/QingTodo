import Foundation
import Testing
@testable import QingCore

struct OverviewCardTests {
    var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        return c
    }

    /// Sunday 2026-11-15 15:00 Shanghai.
    var now: Date { at(15, 15) }

    func at(_ d: Int, _ hour: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 11, day: d, hour: hour))!
    }

    func open(due: Date?) -> FakeTask {
        let t = FakeTask(.open)
        t.dueDate = due
        return t
    }

    func doneToday(generated: Bool = false) -> FakeTask {
        let t = FakeTask(.completed)
        t.completedAt = at(15, 9)
        t.isGenerated = generated
        return t
    }

    func center(_ tasks: [FakeTask]) -> OverviewCard {
        OverviewCard.taskCenter(tasks, now: now, calendar: calendar)
    }

    @Test func openTasksTodayShowRemainingDoneAndOverdue() {
        let card = center([open(due: at(15)), open(due: at(15)), open(due: at(12)), open(due: at(16)), doneToday(), doneToday(), doneToday(generated: true)])
        #expect(card.title == "11月15日 · 周日")
        #expect(card.headline == "还有 3 件事")
        #expect(card.detail == "已完成 2 件 · 逾期 1 件")
        #expect(card.ring == OverviewCard.Ring(done: 2, total: 5))
        #expect(card.spoken == "11月15日 周日，还有 3 件事，已完成 2 件，逾期 1 件")
    }

    @Test func zeroPartsAreLeftOut() {
        let card = center([open(due: at(15))])
        #expect(card.detail == nil)
        #expect(card.ring == OverviewCard.Ring(done: 0, total: 1))
        #expect(card.spoken == "11月15日 周日，还有 1 件事")
    }

    @Test func allDoneToday() {
        let card = center([doneToday(), doneToday()])
        #expect(card.headline == "今天的事都做完了")
        #expect(card.detail == "已完成 2 件")
        #expect(card.ring == OverviewCard.Ring(done: 2, total: 2))
    }

    @Test func nothingTodayButTomorrow() {
        let card = center([open(due: at(16)), open(due: at(16, 20))])
        #expect(card.headline == "今天没有安排")
        #expect(card.detail == "明天 2 件")
        #expect(card.ring == nil)
    }

    @Test func nothingTodayOrTomorrow() {
        let card = center([open(due: at(20)), open(due: nil)])
        #expect(card.headline == "今天和明天都没有安排")
        #expect(card.detail == "在下方输入框添加")
        #expect(card.ring == nil)
    }

    @Test func inboxCountsOpenUndatedTasks() {
        let goal = open(due: nil)
        goal.isGoal = true
        let card = OverviewCard.inbox([open(due: nil), open(due: nil), open(due: at(15)), doneToday(), goal])
        #expect(card.title == "收集箱")
        #expect(card.headline == "2 件待整理")
        #expect(card.detail == "没有截止日期的任务都在这里")
        #expect(card.ring == nil)
    }

    @Test func emptyInbox() {
        let card = OverviewCard.inbox([FakeTask]())
        #expect(card.headline == "收集箱是空的")
        #expect(card.detail == "在下方输入框添加")
    }

    // MARK: Goals

    @Test func goalsCardCountsThisWeeksCheckInsFromTheConfiguredWeekStart() {
        // Week starts Monday: Mon 11-09 ... Sun 11-15. 11-08 (Sun) is last week.
        let dates = [at(8, 20), at(9, 8), at(12, 9), at(15, 7)]
        let card = OverviewCard.goals(openCount: 4, hasGoals: true, checkInDates: dates, now: now, firstWeekday: 2, calendar: calendar)
        #expect(card.title == "本周")
        #expect(card.headline == "打卡 3 次")
        // The reached count moved to the status tag (palette DESIGN.md); today's check-ins took its place.
        #expect(card.detail == "4 个进行中 · 今天打卡 1 次")
        #expect(card.ring == nil)
        #expect(card.spoken == "本周，打卡 3 次，4 个进行中，今天打卡 1 次")

        // Week starts Sunday: Sun 11-15 only.
        let sunday = OverviewCard.goals(openCount: 4, hasGoals: true, checkInDates: dates, now: now, firstWeekday: 1, calendar: calendar)
        #expect(sunday.headline == "打卡 1 次")
        #expect(sunday.detail == "4 个进行中 · 今天打卡 1 次")
    }

    @Test func goalsCardWithoutCheckInsOrGoals() {
        let quiet = OverviewCard.goals(openCount: 2, hasGoals: true, checkInDates: [], now: now, firstWeekday: 2, calendar: calendar)
        #expect(quiet.headline == "本周还没打卡")
        #expect(quiet.ring == nil)

        let empty = OverviewCard.goals(openCount: 0, hasGoals: false, checkInDates: [], now: now, firstWeekday: 2, calendar: calendar)
        #expect(empty.headline == "还没有目标")
        #expect(empty.detail == "从右上角新建一个")
        #expect(empty.ring == nil)

        let allDone = OverviewCard.goals(openCount: 0, hasGoals: true, checkInDates: [], now: now, firstWeekday: 2, calendar: calendar)
        #expect(allDone.headline == "没有进行中的目标")
        #expect(allDone.detail == "从右上角新建一个")
        #expect(allDone.ring == nil)
    }

    // Calendar day block (unify EXPERIENCE.md, State Patterns).

    func day(_ kind: OverviewCard.DayKind, completed: Int = 0, planned: Int = 0, dueOpen: Int = 0) -> OverviewCard {
        OverviewCard.calendarDay(title: "11月24日 星期二", kind: kind, completed: completed, planned: planned, dueOpen: dueOpen)
    }

    @Test func todayWithEntriesAndOpenTasksDue() {
        let card = day(.today, completed: 5, dueOpen: 3)
        #expect(card.title == "11月24日 星期二 · 今天")
        #expect(card.headline == "完成了 5 件事")
        #expect(card.detail == "今天截止的还有 3 项没做完")
        #expect(card.ring == nil)
        #expect(card.spoken == "11月24日 星期二，今天，完成了 5 件事，今天截止的还有 3 项没做完")
    }

    @Test func todayWithNothingDone() {
        let card = day(.today)
        #expect(card.headline == "今天还没有完成记录")
        #expect(card.detail == nil)
        #expect(card.spoken == "11月24日 星期二，今天，今天还没有完成记录")
    }

    @Test func pastDays() {
        #expect(day(.past, completed: 9).headline == "完成了 9 件事")
        let empty = day(.past)
        #expect(empty.title == "11月24日 星期二")
        #expect(empty.headline == "这一天没有完成记录")
        #expect(empty.detail == nil)
    }

    @Test func pastDayWithOpenTasksDueSaysSo() {
        let card = day(.past, completed: 1, dueOpen: 2)
        #expect(card.detail == "当天截止的还有 2 项没做完")
        #expect(card.spoken == "11月24日 星期二，完成了 1 件事，当天截止的还有 2 项没做完")
    }

    @Test func futureDays() {
        let planned = day(.future, planned: 2)
        #expect(planned.headline == "已安排 2 项")
        #expect(planned.detail == "做完的事会记在这里")
        let empty = day(.future)
        #expect(empty.headline == "这一天还没到")
        #expect(empty.detail == nil)
    }

    // Paper palette: the count is pulled out of the sentence as a big number.

    @Test func bigNumberAndUnit() {
        let center = center([open(due: at(15)), open(due: at(15)), doneToday()])
        #expect(center.number == 2 && center.unit == "件事还没做")
        #expect(center.headline == "还有 2 件事")
        #expect(OverviewCard.inbox([open(due: nil)]).number == 1)
        #expect(OverviewCard.inbox([open(due: nil)]).unit == "件待整理")
        let day = OverviewCard.calendarDay(title: "11月24日 星期二", kind: .today, completed: 5, planned: 0, dueOpen: 0)
        #expect(day.number == 5 && day.unit == "件事完成了")
        let future = OverviewCard.calendarDay(title: "11月26日 星期四", kind: .future, completed: 0, planned: 2, dueOpen: 0)
        #expect(future.number == 2 && future.unit == "项已安排")
        let week = OverviewCard.goals(openCount: 2, hasGoals: true, checkInDates: [at(15, 9)], now: now, firstWeekday: 2, calendar: calendar)
        #expect(week.number == 1 && week.unit == "次打卡")
    }

    @Test func sentencesWithoutACountKeepTheHeadline() {
        let done = center([doneToday()])
        #expect(done.number == nil)
        #expect(done.headline == "今天的事都做完了")
        #expect(OverviewCard.inbox([FakeTask]()).number == nil)
        #expect(OverviewCard.calendarDay(title: "t", kind: .past, completed: 0, planned: 0, dueOpen: 0).number == nil)
    }
}
