import Foundation
import Testing
@testable import QingCore

struct InboxQueryTests {
    let now = Date(timeIntervalSince1970: 1_000_000)

    func task(_ title: String, _ status: TaskStatus = .open, due: Date? = nil, sortOrder: Int = 0) -> FakeTask {
        let t = FakeTask(status, sortOrder: sortOrder)
        t.title = title
        t.dueDate = due
        return t
    }

    @Test func showsOnlyTasksWithoutDueDate() {
        let undated = task("整理")
        let dated = task("交水费", due: now)
        #expect(InboxQuery.openTasks([undated, dated], sort: .manual).map(\.title) == ["整理"])
        #expect(InboxQuery.openCount([undated, dated]) == 1)
    }

    @Test func leavesOutGoalsWontDoAndTrash() {
        let goal = task("阅读")
        goal.isGoal = true
        let wontDo = task("放弃", .wontDo)
        let trashed = task("删掉")
        trashed.deletedAt = now
        let kept = task("留下")
        let all = [goal, wontDo, trashed, kept]
        #expect(InboxQuery.openTasks(all, sort: .manual).map(\.title) == ["留下"])
        #expect(InboxQuery.openCount(all) == 1)
        #expect(InboxQuery.completedTasks(all).isEmpty)
    }

    @Test func completedGroupHoldsUndatedCompletedTasksNewestFirst() {
        let older = task("旧", .completed)
        older.completedAt = now
        let newer = task("新", .completed)
        newer.completedAt = now.addingTimeInterval(60)
        let datedDone = task("有日期", .completed, due: now)
        datedDone.completedAt = now
        #expect(InboxQuery.completedTasks([older, newer, datedDone]).map(\.title) == ["新", "旧"])
    }

    @Test func openTasksFollowTheSortMode() {
        let b = task("b", sortOrder: 0)
        let a = task("a", sortOrder: 1)
        #expect(InboxQuery.openTasks([b, a], sort: .manual).map(\.title) == ["b", "a"])
        #expect(InboxQuery.openTasks([b, a], sort: .title).map(\.title) == ["a", "b"])
    }

    @Test func dueDateSortIsNotOfferedAndFallsBackToManual() {
        #expect(TaskSort.inboxOptions == [.manual, .priority, .title])
        #expect(TaskSort.dueDate.inboxEffective == .manual)
        #expect(TaskSort.priority.inboxEffective == .priority)
    }
}
