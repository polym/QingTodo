import Foundation

/// Lifecycle status of a task. Orthogonal to deletion (see ADR 0003).
public enum TaskStatus: String, Codable, Sendable, CaseIterable {
    case open
    case completed
    case wontDo = "wont_do"
}

/// Kind of a task container. Smart lists and system lists are views, not stored lists.
public enum ListKind: String, Codable, Sendable {
    case inbox
    case user
    /// Hidden container for goals and the tasks they generate.
    case goals
}

/// The persistence-agnostic shape of a task that domain rules operate on.
/// The SwiftData model conforms to it; tests use a plain class.
public protocol TaskRecord: AnyObject {
    var title: String { get }
    var priority: TaskPriority { get }
    var status: TaskStatus { get set }
    var completedAt: Date? { get set }
    var deletedAt: Date? { get set }
    /// True when the task was trashed as part of deleting its list (ADR 0003).
    var deletedWithList: Bool { get set }
    var dueDate: Date? { get }
    var sortOrder: Int { get }
    /// Goals live on the Goals tab and are never shown as tasks.
    var isGoal: Bool { get }
    /// Created by a goal (a check-in or finishing a checklist goal).
    var isGenerated: Bool { get }
}

extension TaskRecord {
    /// Open and not in the trash: the only tasks that count toward badges.
    public var isActiveOpen: Bool {
        status == .open && deletedAt == nil
    }

    /// `open -> completed`. No-op for tasks in any other status.
    public func complete(at date: Date) {
        guard status == .open else { return }
        status = .completed
        completedAt = date
    }

    /// Checkbox tap: `open <-> completed`. Won't-do tasks are left unchanged.
    public func toggleCompletion(at date: Date) {
        switch status {
        case .open: complete(at: date)
        case .completed: reopen()
        case .wontDo: break
        }
    }

    /// Back to `open` from `completed` or `wontDo` (used by undo and un-checking).
    public func reopen() {
        status = .open
        completedAt = nil
    }
}

public enum TaskQueries {
    /// Badge count for a list: open tasks that are not deleted.
    public static func openCount(_ tasks: some Sequence<some TaskRecord>) -> Int {
        tasks.reduce(0) { $0 + ($1.isActiveOpen ? 1 : 0) }
    }

    /// Open, non-deleted tasks in manual order.
    public static func openTasks<T: TaskRecord>(_ tasks: some Sequence<T>) -> [T] {
        tasks.filter(\.isActiveOpen).sorted { $0.sortOrder < $1.sortOrder }
    }

    /// Completed, non-deleted tasks, most recently completed first.
    public static func completedTasks<T: TaskRecord>(_ tasks: some Sequence<T>) -> [T] {
        tasks
            .filter { $0.status == .completed && $0.deletedAt == nil }
            .sorted { ($0.completedAt ?? .distantPast) > ($1.completedAt ?? .distantPast) }
    }

    /// Sort order for a newly added task, which goes to the bottom of the list.
    public static func nextSortOrder(after tasks: some Sequence<some TaskRecord>) -> Int {
        (tasks.map(\.sortOrder).max() ?? -1) + 1
    }
}
