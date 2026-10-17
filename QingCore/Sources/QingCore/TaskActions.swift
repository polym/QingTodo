import Foundation

public enum TaskPriority: Int, CaseIterable, Comparable, Sendable {
    case none = 0
    case low = 1
    case medium = 2
    case high = 3

    /// Maps a persisted value, treating unknown values as `.none`.
    public init(storedValue: Int) {
        self = TaskPriority(rawValue: storedValue) ?? .none
    }

    public static func < (lhs: TaskPriority, rhs: TaskPriority) -> Bool {
        lhs.rawValue < rhs.rawValue
    }
}

extension TaskRecord {
    /// `open -> wontDo`. No-op for tasks in any other status.
    public func markWontDo() {
        guard status == .open else { return }
        status = .wontDo
    }

    /// Moves a single task to the trash, keeping its status (ADR 0003).
    public func trash(at date: Date) {
        guard deletedAt == nil else { return }
        deletedAt = date
        deletedWithList = false
    }
}

/// Date presets offered by the "set date" swipe action.
public enum QuickDate: CaseIterable, Sendable {
    case today
    case tomorrow
    case nextMonday
    case none

    /// Start of the target day in `calendar`, or nil to clear the date.
    public func date(relativeTo now: Date, calendar: Calendar = .current) -> Date? {
        let today = calendar.startOfDay(for: now)
        switch self {
        case .today:
            return today
        case .tomorrow:
            return calendar.date(byAdding: .day, value: 1, to: today)
        case .nextMonday:
            // Strictly after today, so on a Monday this is a week later.
            return calendar.nextDate(
                after: today,
                matching: DateComponents(weekday: 2),
                matchingPolicy: .nextTime
            )
        case .none:
            return nil
        }
    }
}
