import Foundation
import Testing
@testable import QingCore

struct TaskSortTests {
    let base = Date(timeIntervalSince1970: 1_000_000)

    func task(_ title: String, order: Int, due: Date? = nil, priority: TaskPriority = .none) -> FakeTask {
        let t = FakeTask(sortOrder: order)
        t.title = title
        t.dueDate = due
        t.priority = priority
        return t
    }

    @Test func manualUsesSortOrder() {
        let tasks = [task("b", order: 2), task("a", order: 0), task("c", order: 1)]
        #expect(TaskSort.manual.sorted(tasks).map(\.title) == ["a", "c", "b"])
    }

    @Test func dueDateIsAscendingWithUndatedLast() {
        let tasks = [
            task("none", order: 0),
            task("late", order: 1, due: base.addingTimeInterval(100)),
            task("early", order: 2, due: base),
        ]
        #expect(TaskSort.dueDate.sorted(tasks).map(\.title) == ["early", "late", "none"])
    }

    @Test func dueDateTiesFallBackToManualOrder() {
        let tasks = [task("second", order: 5, due: base), task("first", order: 1, due: base)]
        #expect(TaskSort.dueDate.sorted(tasks).map(\.title) == ["first", "second"])
    }

    @Test func priorityIsHighestFirst() {
        let tasks = [
            task("none", order: 0),
            task("high", order: 1, priority: .high),
            task("low", order: 2, priority: .low),
            task("medium", order: 3, priority: .medium),
        ]
        #expect(TaskSort.priority.sorted(tasks).map(\.title) == ["high", "medium", "low", "none"])
    }

    @Test func titleIsLocalizedAndCaseInsensitive() {
        let tasks = [task("b", order: 0), task("C", order: 1), task("a", order: 2), task("a2", order: 3), task("a10", order: 4)]
        #expect(TaskSort.title.sorted(tasks).map(\.title) == ["a", "a2", "a10", "b", "C"])
    }

    @Test func unknownStoredValueFallsBackToManual() {
        #expect(TaskSort(storedValue: "bogus") == .manual)
        #expect(TaskSort(storedValue: "priority") == .priority)
    }
}
