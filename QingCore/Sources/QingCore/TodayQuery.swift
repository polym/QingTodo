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

/// The three groups of the task center: today (overdue first), tomorrow, and completed today.
public struct TaskCenterGroups<T: TaskRecord> {
    public let today: [T]
    public let tomorrow: [T]
    public let completedToday: [T]
    private let overdueIDs: Set<ObjectIdentifier>

    init(overdue: [T], today: [T], tomorrow: [T], completedToday: [T]) {
        self.today = overdue + today
        self.tomorrow = tomorrow
        self.completedToday = completedToday
        self.overdueIDs = Set(overdue.map(ObjectIdentifier.init))
    }

    /// Whether a task in the today group is overdue and gets the "overdue" badge.
    public func isOverdue(_ task: T) -> Bool {
        overdueIDs.contains(ObjectIdentifier(task))
    }

    public var isEmpty: Bool { today.isEmpty && tomorrow.isEmpty && completedToday.isEmpty }
}

extension TodayQuery {
    /// Whether a task belongs to tomorrow: not in Today, and due or starting tomorrow.
    public static func isTomorrow(_ task: some TaskRecord, now: Date, calendar: Calendar = .current) -> Bool {
        guard bucket(of: task, now: now, calendar: calendar) == nil else { return false }
        let startOfToday = calendar.startOfDay(for: now)
        guard let tomorrow = calendar.date(byAdding: .day, value: 1, to: startOfToday) else { return false }
        if let due = task.dueDate, calendar.isDate(due, inSameDayAs: tomorrow) { return true }
        if let start = task.startDate, calendar.isDate(start, inSameDayAs: tomorrow) { return true }
        return false
    }

    /// Groups for the task center. Open groups use `include` (default: active open tasks);
    /// completed today is every non-deleted task completed today, whatever its dates.
    public static func taskCenter<T: TaskRecord>(
        _ tasks: some Sequence<T>,
        now: Date,
        calendar: Calendar = .current,
        include: (T) -> Bool = { $0.isActiveOpen }
    ) -> TaskCenterGroups<T> {
        let all = tasks.filter { !$0.isGoal }
        let todayGroups = groups(all, now: now, calendar: calendar, include: include)
        let tomorrow = all
            .filter { include($0) && isTomorrow($0, now: now, calendar: calendar) }
            .sorted { a, b in
                switch (a.dueDate, b.dueDate) {
                case let (x?, y?) where x != y: x < y
                case (_?, nil): true
                case (nil, _?): false
                default: a.sortOrder < b.sortOrder
                }
            }
        let completed = TaskQueries.completedTasks(all).filter { task in
            guard let done = task.completedAt else { return false }
            return calendar.isDate(done, inSameDayAs: now)
        }
        return TaskCenterGroups(
            overdue: todayGroups.overdue,
            today: todayGroups.today,
            tomorrow: tomorrow,
            completedToday: completed
        )
    }
}
