import Foundation
import Testing
@testable import QingCore

final class FakeTask: TaskRecord {
    var title = ""
    var priority: TaskPriority = .none
    var status: TaskStatus
    var completedAt: Date?
    var deletedAt: Date?
    var deletedWithList = false
    var startDate: Date?
    var dueDate: Date?
    var sortOrder: Int
    var isGoal = false
    var isGenerated = false

    init(_ status: TaskStatus = .open, sortOrder: Int = 0, deletedAt: Date? = nil) {
        self.status = status
        self.sortOrder = sortOrder
        self.deletedAt = deletedAt
    }
}

struct TaskTransitionTests {
    let now = Date(timeIntervalSince1970: 1_000_000)

    @Test func completingOpenTaskSetsCompletedAt() {
        let task = FakeTask()
        task.complete(at: now)
        #expect(task.status == .completed)
        #expect(task.completedAt == now)
    }

    @Test func completingWontDoTaskIsNoOp() {
        let task = FakeTask(.wontDo)
        task.complete(at: now)
        #expect(task.status == .wontDo)
        #expect(task.completedAt == nil)
    }

    @Test func reopenClearsCompletedAt() {
        let task = FakeTask()
        task.complete(at: now)
        task.reopen()
        #expect(task.status == .open)
        #expect(task.completedAt == nil)
    }

    @Test func toggleCompletesOpenAndReopensCompleted() {
        let task = FakeTask()
        task.toggleCompletion(at: now)
        #expect(task.status == .completed)
        task.toggleCompletion(at: now)
        #expect(task.status == .open)
        #expect(task.completedAt == nil)
    }

    @Test func toggleLeavesWontDoAlone() {
        let task = FakeTask(.wontDo)
        task.toggleCompletion(at: now)
        #expect(task.status == .wontDo)
    }

    @Test func reopenKeepsDeletionUntouched() {
        let task = FakeTask(.completed, deletedAt: now)
        task.reopen()
        #expect(task.deletedAt == now)
    }
}

struct TaskQueryTests {
    let now = Date(timeIntervalSince1970: 1_000_000)

    @Test func openCountExcludesCompletedWontDoAndDeleted() {
        let tasks = [
            FakeTask(.open),
            FakeTask(.open),
            FakeTask(.completed),
            FakeTask(.wontDo),
            FakeTask(.open, deletedAt: now),
        ]
        #expect(TaskQueries.openCount(tasks) == 2)
    }

    @Test func openCountOfEmptyListIsZero() {
        #expect(TaskQueries.openCount([FakeTask]()) == 0)
    }

    @Test func openTasksAreSortedBySortOrder() {
        let a = FakeTask(sortOrder: 2)
        let b = FakeTask(sortOrder: 0)
        let c = FakeTask(.completed, sortOrder: 1)
        #expect(TaskQueries.openTasks([a, b, c]).map(\.sortOrder) == [0, 2])
    }

    @Test func completedTasksAreNewestFirstAndExcludeDeleted() {
        let older = FakeTask(.completed)
        older.completedAt = now
        let newer = FakeTask(.completed)
        newer.completedAt = now.addingTimeInterval(60)
        let trashed = FakeTask(.completed, deletedAt: now)
        trashed.completedAt = now.addingTimeInterval(120)
        let result = TaskQueries.completedTasks([older, FakeTask(.open), newer, trashed, FakeTask(.wontDo)])
        #expect(result.map(\.completedAt) == [newer.completedAt, older.completedAt])
    }

    @Test func nextSortOrderAppendsToBottom() {
        let tasks = [FakeTask(sortOrder: 3), FakeTask(.completed, sortOrder: 7)]
        #expect(TaskQueries.nextSortOrder(after: tasks) == 8)
    }

    @Test func nextSortOrderOfEmptyListIsZero() {
        #expect(TaskQueries.nextSortOrder(after: [FakeTask]()) == 0)
    }
}

struct QuickAddTests {
    @Test(arguments: ["", "   ", "\n\t "])
    func blankInputCreatesNothing(_ input: String) {
        #expect(QuickAdd.title(from: input) == nil)
    }

    @Test func titleIsTrimmed() {
        #expect(QuickAdd.title(from: "  买牛奶 \n") == "买牛奶")
    }
}

struct UndoToastTests {
    let now = Date(timeIntervalSince1970: 1_000_000)

    @Test func expiresAfterThreeSeconds() {
        let toast = UndoToast(message: "已完成", now: now)
        #expect(!toast.isExpired(at: now.addingTimeInterval(2.9)))
        #expect(toast.isExpired(at: now.addingTimeInterval(3)))
    }

    @Test func eachToastHasDistinctId() {
        #expect(UndoToast(message: "a", now: now) != UndoToast(message: "a", now: now))
    }
}
