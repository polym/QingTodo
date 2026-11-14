import Foundation

/// Retention rules for the trash (ADR 0003).
public enum TrashRules {
    public static let retentionDays = 30

    /// True once an item has been in the trash for `retentionDays`.
    public static func isExpired(deletedAt: Date?, now: Date, calendar: Calendar = .current) -> Bool {
        guard let deletedAt,
              let purgeAt = calendar.date(byAdding: .day, value: retentionDays, to: deletedAt)
        else { return false }
        return now >= purgeAt
    }

    /// Whole days left before an item is purged, never negative.
    public static func daysLeft(deletedAt: Date, now: Date, calendar: Calendar = .current) -> Int {
        let elapsed = calendar.dateComponents(
            [.day],
            from: calendar.startOfDay(for: deletedAt),
            to: calendar.startOfDay(for: now)
        ).day ?? 0
        return max(retentionDays - elapsed, 0)
    }

    /// Tasks trashed on their own, i.e. not as part of deleting their list. Deleted goals
    /// are not listed: they come back only through the undo toast.
    public static func looseTasks<T: TaskRecord>(_ tasks: some Sequence<T>) -> [T] {
        tasks
            .filter { $0.deletedAt != nil && !$0.deletedWithList && !$0.isGoal }
            .sorted { ($0.deletedAt ?? .distantPast) > ($1.deletedAt ?? .distantPast) }
    }
}

extension TaskRecord {
    /// Takes a task out of the trash with its original status.
    public func restore() {
        deletedAt = nil
        deletedWithList = false
    }
}

extension ListDeletion {
    /// Restores the tasks that were trashed together with their list.
    public static func restoreTasks(of tasks: some Sequence<some TaskRecord>) {
        for task in tasks where task.deletedWithList {
            task.restore()
        }
    }
}

public enum WontDo {
    /// Won't-do tasks that are not in the trash.
    public static func tasks<T: TaskRecord>(_ tasks: some Sequence<T>) -> [T] {
        tasks.filter { $0.status == .wontDo && $0.deletedAt == nil }
    }

    /// "Clear all" moves won't-do tasks to the trash rather than deleting them (ADR 0003).
    public static func clearAll(_ tasks: some Sequence<some TaskRecord>, at date: Date) {
        for task in tasks where task.status == .wontDo {
            task.trash(at: date)
        }
    }
}
