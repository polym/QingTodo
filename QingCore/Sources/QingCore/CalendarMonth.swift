import Foundation

/// Month grid layout for the Calendar tab.
public enum CalendarMonth {
    /// Days of the month containing `date`, padded with nils so the grid is whole weeks
    /// starting on `firstWeekday` (1 = Sunday, 2 = Monday). Each day is its start of day.
    public static func grid(containing date: Date, firstWeekday: Int, calendar: Calendar = .current) -> [Date?] {
        guard let interval = calendar.dateInterval(of: .month, for: date),
              let range = calendar.range(of: .day, in: .month, for: date)
        else { return [] }

        let first = interval.start
        let leading = (calendar.component(.weekday, from: first) - firstWeekday + 7) % 7
        var cells: [Date?] = Array(repeating: nil, count: leading)
        for offset in 0..<range.count {
            cells.append(calendar.date(byAdding: .day, value: offset, to: first))
        }
        let trailing = (7 - cells.count % 7) % 7
        cells.append(contentsOf: Array(repeating: nil, count: trailing))
        return cells
    }

    /// Very short weekday symbols ordered from `firstWeekday`.
    public static func weekdaySymbols(firstWeekday: Int, calendar: Calendar = .current) -> [String] {
        let symbols = calendar.veryShortStandaloneWeekdaySymbols
        let shift = (firstWeekday - 1) % symbols.count
        return Array(symbols[shift...] + symbols[..<shift])
    }

    /// First day of the month `value` months away from the month containing `date`.
    public static func month(byAdding value: Int, to date: Date, calendar: Calendar = .current) -> Date? {
        guard let start = calendar.dateInterval(of: .month, for: date)?.start else { return nil }
        return calendar.date(byAdding: .month, value: value, to: start)
    }
}

public enum DayMarker: Sendable {
    case none
    /// Has tasks due that day.
    case normal
    /// Has an open task due on a day before today.
    case overdue
}

public struct DayTasks<T: TaskRecord> {
    public let open: [T]
    public let completed: [T]
}

/// Per-day task queries for the Calendar tab. Tasks are placed by due date.
public enum CalendarDay {
    /// Shown on the calendar: not deleted and not won't-do.
    static func isShown(_ task: some TaskRecord) -> Bool {
        task.deletedAt == nil && task.status != .wontDo && task.dueDate != nil
    }

    public static func tasks<T: TaskRecord>(on day: Date, from tasks: some Sequence<T>, calendar: Calendar = .current) -> DayTasks<T> {
        let onDay = tasks.filter { task in
            guard isShown(task), let due = task.dueDate else { return false }
            return calendar.isDate(due, inSameDayAs: day)
        }
        return DayTasks(
            open: onDay.filter { $0.status == .open }.sorted { $0.sortOrder < $1.sortOrder },
            completed: TaskQueries.completedTasks(onDay)
        )
    }

    public static func marker(for day: Date, tasks: some Sequence<some TaskRecord>, now: Date, calendar: Calendar = .current) -> DayMarker {
        markers(in: [day], tasks: tasks, now: now, calendar: calendar)[calendar.startOfDay(for: day)] ?? .none
    }

    /// Markers for the given days, keyed by start of day. Days without tasks are omitted.
    public static func markers(
        in days: some Sequence<Date>,
        tasks: some Sequence<some TaskRecord>,
        now: Date,
        calendar: Calendar = .current
    ) -> [Date: DayMarker] {
        let today = calendar.startOfDay(for: now)
        var byDay: [Date: DayMarker] = [:]
        for task in tasks where isShown(task) {
            guard let due = task.dueDate else { continue }
            let day = calendar.startOfDay(for: due)
            if task.status == .open && day < today {
                byDay[day] = .overdue
            } else if byDay[day] == nil {
                byDay[day] = .normal
            }
        }
        let wanted = Set(days.map { calendar.startOfDay(for: $0) })
        return byDay.filter { wanted.contains($0.key) }
    }
}
