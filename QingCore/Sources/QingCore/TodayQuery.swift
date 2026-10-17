import Foundation

public enum TodayBucket: Sendable {
    case overdue
    case today
}

public struct TodayGroups<T: TaskRecord> {
    public let overdue: [T]
    public let today: [T]

    /// Badge count for the Today smart list.
    public var count: Int { overdue.count + today.count }
    public var isEmpty: Bool { overdue.isEmpty && today.isEmpty }
}

/// Derivation rules for the Today smart list (ADR 0004).
public enum TodayQuery {
    /// Which Today group a task falls into by its dates alone, or nil if it is not in Today.
    public static func bucket(of task: some TaskRecord, now: Date, calendar: Calendar = .current) -> TodayBucket? {
        let startOfToday = calendar.startOfDay(for: now)
        guard let startOfTomorrow = calendar.date(byAdding: .day, value: 1, to: startOfToday) else { return nil }

        if let due = task.dueDate {
            if due < startOfToday { return .overdue }
            if due < startOfTomorrow { return .today }
        }
        if let start = task.startDate, start < startOfTomorrow {
            return .today
        }
        return nil
    }

    /// Splits tasks into overdue and today groups. By default only open, non-deleted
    /// tasks are included; callers can widen this, e.g. to keep a just-completed task
    /// visible while its animation plays.
    public static func groups<T: TaskRecord>(
        _ tasks: some Sequence<T>,
        now: Date,
        calendar: Calendar = .current,
        include: (T) -> Bool = { $0.isActiveOpen }
    ) -> TodayGroups<T> {
        var overdue: [T] = []
        var today: [T] = []
        for task in tasks where include(task) {
            switch bucket(of: task, now: now, calendar: calendar) {
            case .overdue: overdue.append(task)
            case .today: today.append(task)
            case nil: break
            }
        }
        overdue.sort { ($0.dueDate ?? .distantPast) < ($1.dueDate ?? .distantPast) }
        today.sort { a, b in
            switch (a.dueDate, b.dueDate) {
            case let (x?, y?) where x != y: x < y
            case (_?, nil): true
            case (nil, _?): false
            default: a.sortOrder < b.sortOrder
            }
        }
        return TodayGroups(overdue: overdue, today: today)
    }
}
