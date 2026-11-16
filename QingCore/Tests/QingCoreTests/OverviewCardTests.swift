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
}
