import Foundation

/// How many tasks were completed on a day, bucketed for the calendar heat colors.
public enum HeatLevel: Int, Sendable, CaseIterable {
    case none = 0
    case low
    case medium
    case high
    case top

    /// 0 / 1-2 / 3-4 / 5-7 / 8 or more.
    public init(count: Int) {
        switch count {
        case ...0: self = .none
        case 1...2: self = .low
        case 3...4: self = .medium
        case 5...7: self = .high
        default: self = .top
        }
    }
}

/// Rules for the Calendar tab, which reviews what was done. Tasks are placed on the
/// local day of `completedAt`, not of their due date.
public enum CalendarReview {
    /// A completed, non-deleted task that is not a goal itself. Goals are left out
    /// because the tasks they generate are counted instead.
    public static func isRecorded(_ task: some TaskRecord) -> Bool {
        task.status == .completed && task.deletedAt == nil && !task.isGoal && task.completedAt != nil
    }

    /// Tasks completed on `day`, earliest first.
    public static func completed<T: TaskRecord>(on day: Date, from tasks: some Sequence<T>, calendar: Calendar = .current) -> [T] {
        tasks
            .filter { isRecorded($0) && calendar.isDate($0.completedAt!, inSameDayAs: day) }
            .sorted { $0.completedAt! < $1.completedAt! }
    }

    /// Completed-task counts keyed by start of day. Days with none are omitted.
    public static func counts(from tasks: some Sequence<some TaskRecord>, calendar: Calendar = .current) -> [Date: Int] {
        var counts: [Date: Int] = [:]
        for task in tasks where isRecorded(task) {
            counts[calendar.startOfDay(for: task.completedAt!), default: 0] += 1
        }
        return counts
    }

    /// Open tasks due on `day`, for the "not done" hint on past days and today and the
    /// "planned" hint on future days. Only the due date counts, not the start date.
    public static func dueOpenCount(on day: Date, from tasks: some Sequence<some TaskRecord>, calendar: Calendar = .current) -> Int {
        tasks.reduce(0) { count, task in
            guard task.isActiveOpen, !task.isGoal, let due = task.dueDate, calendar.isDate(due, inSameDayAs: day) else { return count }
            return count + 1
        }
    }

    /// Time labels for rows sorted by completion: a row repeats no label when it was
    /// completed in the same minute as the row above it.
    public static func timeLabelsShown(for times: [Date], calendar: Calendar = .current) -> [Bool] {
        times.indices.map { i in
            guard i > 0 else { return true }
            return !calendar.isDate(times[i], equalTo: times[i - 1], toGranularity: .minute)
        }
    }

    /// Months the calendar can scroll through: from 12 months before the current one (or
    /// the month of the earliest completion, if older) to 12 months after it. Past months
    /// stay reachable even with little history, so the month pager never dead-ends.
    public static func monthRange(earliest: Date?, now: Date, calendar: Calendar = .current) -> [Date] {
        guard let current = calendar.dateInterval(of: .month, for: now)?.start,
              let yearAgo = calendar.date(byAdding: .month, value: -12, to: current) else { return [] }
        let first = earliest.flatMap { calendar.dateInterval(of: .month, for: $0)?.start }.map { min($0, yearAgo) } ?? yearAgo
        guard let last = calendar.date(byAdding: .month, value: 12, to: current) else { return [current] }
        var months: [Date] = []
        var month = first
        while month <= last {
            months.append(month)
            guard let next = calendar.date(byAdding: .month, value: 1, to: month) else { break }
            month = next
        }
        return months
    }
}
