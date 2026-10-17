import Foundation
import Testing
@testable import QingCore

struct TaskActionTests {
    let now = Date(timeIntervalSince1970: 1_000_000)

    @Test func markWontDoFromOpen() {
        let task = FakeTask()
        task.markWontDo()
        #expect(task.status == .wontDo)
        #expect(!task.isActiveOpen)
    }

    @Test func markWontDoFromCompletedIsNoOp() {
        let task = FakeTask()
        task.complete(at: now)
        task.markWontDo()
        #expect(task.status == .completed)
        #expect(task.completedAt == now)
    }

    @Test func trashKeepsStatusAndIsNotMarkedAsListDeletion() {
        let task = FakeTask(.completed)
        task.trash(at: now)
        #expect(task.deletedAt == now)
        #expect(task.status == .completed)
        #expect(!task.deletedWithList)
    }

    @Test func trashingTwiceKeepsFirstDeletionDate() {
        let task = FakeTask()
        task.trash(at: now)
        task.trash(at: now.addingTimeInterval(60))
        #expect(task.deletedAt == now)
    }
}

struct TaskPriorityTests {
    @Test func noneIsDefaultAndLowest() {
        #expect(TaskPriority(rawValue: 0) == TaskPriority.none)
        #expect(TaskPriority.allCases == [.none, .low, .medium, .high])
    }

    @Test func unknownRawValueFallsBackToNone() {
        #expect(TaskPriority(storedValue: 99) == TaskPriority.none)
        #expect(TaskPriority(storedValue: 3) == .high)
    }

    @Test func prioritiesAreOrdered() {
        #expect(TaskPriority.high > .medium)
        #expect(TaskPriority.low > TaskPriority.none)
    }
}

struct QuickDateTests {
    var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        return c
    }

    /// 2026-10-17 15:30 Shanghai, a Saturday.
    var saturday: Date {
        calendar.date(from: DateComponents(year: 2026, month: 10, day: 17, hour: 15, minute: 30))!
    }

    func day(_ y: Int, _ m: Int, _ d: Int) -> Date {
        calendar.date(from: DateComponents(year: y, month: m, day: d))!
    }

    @Test func todayIsStartOfToday() {
        #expect(QuickDate.today.date(relativeTo: saturday, calendar: calendar) == day(2026, 10, 17))
    }

    @Test func tomorrowIsStartOfNextDay() {
        #expect(QuickDate.tomorrow.date(relativeTo: saturday, calendar: calendar) == day(2026, 10, 18))
    }

    @Test func nextMondayFromSaturday() {
        #expect(QuickDate.nextMonday.date(relativeTo: saturday, calendar: calendar) == day(2026, 10, 19))
    }

    @Test func nextMondayFromMondayIsAWeekLater() {
        let monday = day(2026, 10, 19).addingTimeInterval(3600)
        #expect(QuickDate.nextMonday.date(relativeTo: monday, calendar: calendar) == day(2026, 10, 26))
    }

    @Test func noneClearsTheDate() {
        #expect(QuickDate.none.date(relativeTo: saturday, calendar: calendar) == nil)
    }
}
