import Foundation

/// The persistence-agnostic shape of a subtask: a lightweight checklist item under a task.
public protocol SubtaskRecord: AnyObject {
    var title: String { get set }
    var isDone: Bool { get set }
    var sortOrder: Int { get set }
    /// Soft delete (ADR 0002). Deleted subtasks are hidden and only recoverable via undo.
    var deletedAt: Date? { get set }
}

/// Done and total counts of a task's visible subtasks, shown on task rows as "2/5".
public struct SubtaskProgress: Equatable, Sendable {
    public let done: Int
    public let total: Int

    public init(done: Int, total: Int) {
        self.done = done
        self.total = total
    }

    /// Rows show progress only for tasks that have subtasks.
    public var isShown: Bool { total > 0 }
    public var isComplete: Bool { total > 0 && done == total }
    public var text: String { "\(done)/\(total)" }
    public var accessibilityText: String { "子任务已完成 \(done) 项，共 \(total) 项" }
}

public enum SubtaskRules {
    /// Subtasks that are not deleted, in manual order.
    public static func visible<S: SubtaskRecord>(_ subtasks: some Sequence<S>) -> [S] {
        subtasks.filter { $0.deletedAt == nil }.sorted { $0.sortOrder < $1.sortOrder }
    }

    public static func progress(_ subtasks: some Sequence<some SubtaskRecord>) -> SubtaskProgress {
        var done = 0
        var total = 0
        for subtask in subtasks where subtask.deletedAt == nil {
            total += 1
            if subtask.isDone { done += 1 }
        }
        return SubtaskProgress(done: done, total: total)
    }

    /// Sort order for a new subtask, which goes to the bottom. Deleted ones count so
    /// an undone delete never collides with a newer subtask.
    public static func nextSortOrder(after subtasks: some Sequence<some SubtaskRecord>) -> Int {
        (subtasks.map(\.sortOrder).max() ?? -1) + 1
    }

    /// Subtasks can be checked, added, renamed, deleted or reordered only while the
    /// task is open and not in the trash; finished tasks keep their record as is.
    public static func isEditable(parent: some TaskRecord) -> Bool {
        parent.isActiveOpen
    }

    /// Applies an `onMove` to subtasks given in their visible order.
    public static func move(_ subtasks: [some SubtaskRecord], from offsets: IndexSet, to destination: Int) {
        for (index, subtask) in Reorder.move(subtasks, from: offsets, to: destination).enumerated() {
            subtask.sortOrder = index
        }
    }
}

extension SubtaskRecord {
    /// Checkbox tap: done <-> not done.
    public func toggle() {
        isDone.toggle()
    }

    public func softDelete(at date: Date) {
        deletedAt = date
    }

    /// Undo of a delete.
    public func restore() {
        deletedAt = nil
    }
}
