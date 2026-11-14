import Foundation
import Testing
@testable import QingCore

final class FakeSubtask: SubtaskRecord {
    var title: String
    var isDone: Bool
    var sortOrder: Int
    var deletedAt: Date?

    init(_ title: String = "", sortOrder: Int = 0, isDone: Bool = false, deletedAt: Date? = nil) {
        self.title = title
        self.sortOrder = sortOrder
        self.isDone = isDone
        self.deletedAt = deletedAt
    }
}

struct SubtaskRulesTests {
    let now = Date(timeIntervalSince1970: 1_000_000)

    @Test func visibleSubtasksSkipDeletedAndFollowSortOrder() {
        let b = FakeSubtask("b", sortOrder: 2)
        let a = FakeSubtask("a", sortOrder: 0)
        let gone = FakeSubtask("gone", sortOrder: 1, deletedAt: now)
        #expect(SubtaskRules.visible([b, gone, a]).map(\.title) == ["a", "b"])
    }

    @Test func progressCountsOnlyVisibleSubtasks() {
        let subtasks = [
            FakeSubtask(isDone: true),
            FakeSubtask(isDone: true),
            FakeSubtask(),
            FakeSubtask(isDone: true, deletedAt: now),
        ]
        #expect(SubtaskRules.progress(subtasks) == SubtaskProgress(done: 2, total: 3))
    }

    @Test func progressWithNoSubtasksIsHidden() {
        let progress = SubtaskRules.progress([FakeSubtask(deletedAt: now)])
        #expect(progress.total == 0)
        #expect(!progress.isShown)
    }

    @Test func progressIsCompleteOnlyWhenEveryVisibleSubtaskIsDone() {
        #expect(SubtaskProgress(done: 3, total: 3).isComplete)
        #expect(!SubtaskProgress(done: 2, total: 3).isComplete)
        #expect(!SubtaskProgress(done: 0, total: 0).isComplete)
    }

    @Test func newSubtaskGoesAfterAllExistingOnesIncludingDeleted() {
        #expect(SubtaskRules.nextSortOrder(after: [FakeSubtask]()) == 0)
        let subtasks = [FakeSubtask(sortOrder: 0), FakeSubtask(sortOrder: 4, deletedAt: now)]
        #expect(SubtaskRules.nextSortOrder(after: subtasks) == 5)
    }

    @Test func toggleFlipsDoneState() {
        let subtask = FakeSubtask()
        subtask.toggle()
        #expect(subtask.isDone)
        subtask.toggle()
        #expect(!subtask.isDone)
    }

    @Test func subtasksAreEditableOnlyUnderAnOpenUndeletedTask() {
        #expect(SubtaskRules.isEditable(parent: FakeTask(.open)))
        #expect(!SubtaskRules.isEditable(parent: FakeTask(.completed)))
        #expect(!SubtaskRules.isEditable(parent: FakeTask(.wontDo)))
        #expect(!SubtaskRules.isEditable(parent: FakeTask(.open, deletedAt: now)))
    }

    @Test func deletedSubtaskIsHiddenUntilRestored() {
        let subtask = FakeSubtask("a")
        subtask.softDelete(at: now)
        #expect(subtask.deletedAt == now)
        #expect(SubtaskRules.visible([subtask]).isEmpty)
        subtask.restore()
        #expect(SubtaskRules.visible([subtask]).map(\.title) == ["a"])
    }

    @Test func moveRewritesSortOrderOfVisibleSubtasks() {
        let a = FakeSubtask("a", sortOrder: 0)
        let b = FakeSubtask("b", sortOrder: 3)
        let c = FakeSubtask("c", sortOrder: 7)
        SubtaskRules.move([a, b, c], from: IndexSet(integer: 2), to: 0)
        #expect(SubtaskRules.visible([a, b, c]).map(\.title) == ["c", "a", "b"])
    }

    @Test func parentStatusChangesLeaveSubtasksAlone() {
        let task = FakeTask()
        let subtasks = [FakeSubtask(isDone: true), FakeSubtask()]
        task.complete(at: now)
        task.reopen()
        task.markWontDo()
        #expect(subtasks.map(\.isDone) == [true, false])
    }

    @Test func finishingEverySubtaskDoesNotCompleteTheTask() {
        let task = FakeTask()
        let subtask = FakeSubtask()
        subtask.toggle()
        #expect(SubtaskRules.progress([subtask]).isComplete)
        #expect(task.status == .open)
    }

    @Test func progressReadsAsTextAndForVoiceOver() {
        let progress = SubtaskProgress(done: 2, total: 5)
        #expect(progress.text == "2/5")
        #expect(progress.accessibilityText == "子任务已完成 2 项，共 5 项")
    }
}
