import Foundation

/// Which due-date reminders should be pending as local notifications.
public enum ReminderPlan {
    /// Reminders fire at this hour on the due day.
    public static let reminderHour = 9
    /// iOS keeps at most 64 pending local notifications per app.
    public static let maxPending = 64

    public struct Entry<T: TaskRecord> {
        public let task: T
        public let fireDate: Date
    }

    /// Fire time for a due date, or nil if that time has already passed.
    public static func fireDate(dueDate: Date, now: Date, calendar: Calendar = .current) -> Date? {
        guard let fire = calendar.date(
            bySettingHour: reminderHour, minute: 0, second: 0,
            of: calendar.startOfDay(for: dueDate)
        ), fire > now else { return nil }
        return fire
    }

    /// Upcoming reminders for open, non-deleted tasks, soonest first, capped at `limit`.
    public static func make<T: TaskRecord>(
        _ tasks: some Sequence<T>,
        now: Date,
        calendar: Calendar = .current,
        limit: Int = maxPending
    ) -> [Entry<T>] {
        let entries = tasks.compactMap { task -> Entry<T>? in
            guard task.isActiveOpen, let due = task.dueDate,
                  let fire = fireDate(dueDate: due, now: now, calendar: calendar)
            else { return nil }
            return Entry(task: task, fireDate: fire)
        }
        return Array(entries.sorted { $0.fireDate < $1.fireDate }.prefix(limit))
    }
}
