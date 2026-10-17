import Foundation
import Testing
@testable import QingCore

struct ReminderPlanTests {
    var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        return c
    }

    func at(_ day: Int, hour: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 10, day: day, hour: hour))!
    }

    func task(due: Date?, _ status: TaskStatus = .open, order: Int = 0) -> FakeTask {
        let t = FakeTask(status, sortOrder: order)
        t.dueDate = due
        return t
    }

    @Test func firesAtNineOnTheDueDay() {
        #expect(ReminderPlan.fireDate(dueDate: at(18), now: at(17, hour: 15), calendar: calendar) == at(18, hour: 9))
    }

    @Test func dueTodayBeforeNineFiresToday() {
        #expect(ReminderPlan.fireDate(dueDate: at(17), now: at(17, hour: 8), calendar: calendar) == at(17, hour: 9))
    }

    @Test func pastFireTimeIsSkipped() {
        #expect(ReminderPlan.fireDate(dueDate: at(17), now: at(17, hour: 9), calendar: calendar) == nil)
        #expect(ReminderPlan.fireDate(dueDate: at(10), now: at(17), calendar: calendar) == nil)
    }

    @Test func onlyActiveOpenTasksWithDueDatesArePlanned() {
        let open = task(due: at(18))
        let done = task(due: at(18), .completed)
        let wontDo = task(due: at(18), .wontDo)
        let trashed = task(due: at(18))
        trashed.deletedAt = at(17)
        let undated = task(due: nil)
        let plan = ReminderPlan.make([open, done, wontDo, trashed, undated], now: at(17, hour: 15), calendar: calendar)
        #expect(plan.count == 1)
        #expect(plan.first?.task === open)
    }

    @Test func planIsSoonestFirstAndCapped() {
        let tasks = (0..<5).map { task(due: at(20 - $0), order: $0) }
        let plan = ReminderPlan.make(tasks, now: at(17, hour: 15), calendar: calendar, limit: 3)
        #expect(plan.map(\.fireDate) == [at(16 + 2, hour: 9), at(19, hour: 9), at(20, hour: 9)])
    }
}
