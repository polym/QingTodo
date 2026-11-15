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

/// A group in a day's summary line ("工作 2 · 生活 1 · 目标打卡 1").
public enum SummaryGroup: Hashable, Sendable {
    /// A user list, with its manual order.
    case list(name: String, order: Int)
    case inbox
    /// Everything in the hidden goals list: check-ins and finished checklist goals.
    case goals

    public var title: String {
        switch self {
        case .list(let name, _): name
        case .inbox: "收集箱"
        case .goals: "目标打卡"
        }
    }

    /// Tie-break rank: user lists in list order, then the Inbox. Goals are always last.
    fileprivate var tieRank: (Int, Int) {
        switch self {
        case .list(_, let order): (0, order)
        case .inbox: (1, 0)
        case .goals: (2, 0)
        }
    }
}

public struct SummaryItem: Equatable, Sendable {
    public let group: SummaryGroup
    public let count: Int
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

    /// An open, non-deleted task that is due after `today`. Only future days list open
    /// tasks; past days show what was done and today's open tasks live in the task center.
    private static func isPlanned(_ task: some TaskRecord, today: Date, calendar: Calendar) -> Bool {
        guard task.isActiveOpen, !task.isGoal, let due = task.dueDate else { return false }
        return calendar.startOfDay(for: due) > calendar.startOfDay(for: today)
    }

    /// Open tasks due on a future `day`: highest priority first, then manual order.
    /// Empty for today and past days.
    public static func planned<T: TaskRecord>(on day: Date, from tasks: some Sequence<T>, today: Date, calendar: Calendar = .current) -> [T] {
        tasks
            .filter { isPlanned($0, today: today, calendar: calendar) && calendar.isDate($0.dueDate!, inSameDayAs: day) }
            .sorted { a, b in
                if a.priority != b.priority { return a.priority > b.priority }
                return a.sortOrder < b.sortOrder
            }
    }

    /// Planned-task counts keyed by start of day, for the dots in the week strip and
    /// month view. Only days after `today` appear.
    public static func plannedCounts(from tasks: some Sequence<some TaskRecord>, today: Date, calendar: Calendar = .current) -> [Date: Int] {
        var counts: [Date: Int] = [:]
        for task in tasks where isPlanned(task, today: today, calendar: calendar) {
            counts[calendar.startOfDay(for: task.dueDate!), default: 0] += 1
        }
        return counts
    }

    /// Groups for the summary line: most tasks first; ties keep user lists in list order
    /// before the Inbox. The goals group is always last.
    public static func summary<T>(_ tasks: [T], group: (T) -> SummaryGroup) -> [SummaryItem] {
        var counts: [SummaryGroup: Int] = [:]
        for task in tasks { counts[group(task), default: 0] += 1 }
        return counts
            .map { SummaryItem(group: $0.key, count: $0.value) }
            .sorted { a, b in
                if (a.group == .goals) != (b.group == .goals) { return b.group == .goals }
                if a.count != b.count { return a.count > b.count }
                return a.group.tieRank < b.group.tieRank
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

    /// Months the calendar can scroll through: from the month of the earliest completion
    /// (at least the current month) to 12 months after the current one.
    public static func monthRange(earliest: Date?, now: Date, calendar: Calendar = .current) -> [Date] {
        guard let current = calendar.dateInterval(of: .month, for: now)?.start else { return [] }
        let first = earliest.flatMap { calendar.dateInterval(of: .month, for: $0)?.start }.map { min($0, current) } ?? current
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
