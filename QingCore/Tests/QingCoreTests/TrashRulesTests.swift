import Foundation
import Testing
@testable import QingCore

struct TrashRulesTests {
    var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        return c
    }

    func at(_ month: Int, _ day: Int, hour: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour))!
    }

    @Test func notExpiredBeforeThirtyDays() {
        #expect(!TrashRules.isExpired(deletedAt: at(10, 1), now: at(10, 31, hour: 11), calendar: calendar))
    }

    @Test func expiredAtThirtyDays() {
        #expect(TrashRules.isExpired(deletedAt: at(10, 1), now: at(10, 31), calendar: calendar))
    }

    @Test func notDeletedIsNeverExpired() {
        #expect(!TrashRules.isExpired(deletedAt: nil, now: at(12, 31), calendar: calendar))
    }

    @Test func daysLeftCountsDownToPurge() {
        #expect(TrashRules.daysLeft(deletedAt: at(10, 1), now: at(10, 1), calendar: calendar) == 30)
        #expect(TrashRules.daysLeft(deletedAt: at(10, 1), now: at(10, 30), calendar: calendar) == 1)
        #expect(TrashRules.daysLeft(deletedAt: at(10, 1), now: at(11, 5), calendar: calendar) == 0)
    }
}

struct RestoreTests {
    let now = Date(timeIntervalSince1970: 1_000_000)

    @Test func restoreKeepsOriginalStatus() {
        let task = FakeTask(.completed)
        task.trash(at: now)
        task.restore()
        #expect(task.deletedAt == nil)
        #expect(task.status == .completed)
    }

    @Test func restoringListOnlyBringsBackTasksDeletedWithIt() {
        let earlier = FakeTask(.open)
        earlier.trash(at: now.addingTimeInterval(-60))
        let withList = FakeTask(.open)
        ListDeletion.trashTasks(of: [earlier, withList], at: now)

        ListDeletion.restoreTasks(of: [earlier, withList])
        #expect(withList.deletedAt == nil)
        #expect(!withList.deletedWithList)
        #expect(earlier.deletedAt != nil)
    }

    @Test func looseTrashExcludesTasksDeletedWithTheirList() {
        let loose = FakeTask()
        loose.trash(at: now)
        let withList = FakeTask()
        ListDeletion.trashTasks(of: [withList], at: now)
        let live = FakeTask()
        #expect(TrashRules.looseTasks([loose, withList, live]).count == 1)
    }

    @Test func clearingWontDoMovesThemToTrash() {
        let a = FakeTask(.wontDo)
        let b = FakeTask(.open)
        let trashedAlready = FakeTask(.wontDo, deletedAt: now.addingTimeInterval(-60))
        WontDo.clearAll([a, b, trashedAlready], at: now)
        #expect(a.deletedAt == now)
        #expect(a.status == .wontDo)
        #expect(b.deletedAt == nil)
        #expect(trashedAlready.deletedAt == now.addingTimeInterval(-60))
    }

    @Test func wontDoTasksExcludeTrashed() {
        let a = FakeTask(.wontDo)
        let trashed = FakeTask(.wontDo, deletedAt: now)
        #expect(WontDo.tasks([a, trashed, FakeTask()]).count == 1)
    }

    @Test func deletedGoalsAreNotListedInTheTrash() {
        let goal = FakeTask(deletedAt: .now)
        goal.isGoal = true
        let task = FakeTask(deletedAt: .now)
        #expect(TrashRules.looseTasks([goal, task]).map(ObjectIdentifier.init) == [ObjectIdentifier(task)])
    }
}
