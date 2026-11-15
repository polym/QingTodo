import Foundation

/// What the Inbox page shows (ADR 0005): tasks of the Inbox list that have no due date.
/// Goals, won't-do and trashed tasks are never shown.
public enum InboxQuery {
    public static func isShown(_ task: some TaskRecord) -> Bool {
        task.deletedAt == nil && !task.isGoal && task.dueDate == nil && task.status != .wontDo
    }

    /// Open tasks in the page's sort mode.
    public static func openTasks<T: TaskRecord>(_ tasks: some Sequence<T>, sort: TaskSort) -> [T] {
        sort.inboxEffective.sorted(tasks.filter { isShown($0) && $0.status == .open })
    }

    /// Completed tasks, most recently completed first.
    public static func completedTasks<T: TaskRecord>(_ tasks: some Sequence<T>) -> [T] {
        TaskQueries.completedTasks(tasks.filter { isShown($0) })
    }

    /// Count shown on the Inbox segment.
    public static func openCount(_ tasks: some Sequence<some TaskRecord>) -> Int {
        tasks.reduce(0) { $0 + (isShown($1) && $1.status == .open ? 1 : 0) }
    }
}

extension TaskSort {
    /// Sort modes offered on the Inbox page. Sorting by due date makes no sense there.
    public static let inboxOptions: [TaskSort] = [.manual, .priority, .title]

    /// The mode the Inbox actually uses; a stored due-date sort falls back to manual.
    public var inboxEffective: TaskSort {
        Self.inboxOptions.contains(self) ? self : .manual
    }
}
