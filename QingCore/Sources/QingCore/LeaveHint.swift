import Foundation

/// The two pages of the Tasks tab.
public enum TaskPage: Hashable, Sendable {
    case taskCenter
    case inbox
}

/// Message shown when a task leaves the current page because its due date changed.
public enum LeaveHint {
    /// The hint for a task on `page` whose due date became `newDueDate`, or nil if the
    /// task stays on that page.
    public static func message(page: TaskPage, newDueDate: Date?, now: Date, calendar: Calendar = .current) -> String? {
        let startOfToday = calendar.startOfDay(for: now)
        guard let startOfTomorrow = calendar.date(byAdding: .day, value: 1, to: startOfToday),
              let startOfDayAfter = calendar.date(byAdding: .day, value: 2, to: startOfToday)
        else { return nil }

        guard let due = newDueDate else {
            return page == .inbox ? nil : "已移到收集箱"
        }
        if due >= startOfDayAfter {
            return "已安排到 \(dayLabel(due, calendar: calendar))，在日历中查看"
        }
        guard page == .inbox else { return nil }
        return due < startOfTomorrow ? "已安排到今天" : "已安排到明天"
    }

    /// The hint after closing the edit panel: only when the due day actually changed and
    /// the change moved the task off `page`.
    public static func afterEdit(page: TaskPage, from old: Date?, to new: Date?, now: Date, calendar: Calendar = .current) -> String? {
        switch (old, new) {
        case (nil, nil): return nil
        case let (a?, b?) where calendar.isDate(a, inSameDayAs: b): return nil
        default: return message(page: page, newDueDate: new, now: now, calendar: calendar)
        }
    }

    /// "11月17日 周二".
    static func dayLabel(_ date: Date, calendar: Calendar) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.dateFormat = "M月d日 EEE"
        return formatter.string(from: date)
    }
}

/// Message after a task's due date changed from the Calendar tab. Shown with undo, so
/// it only says where the task went; there is no "在日历中查看" here.
public enum CalendarLeaveHint {
    /// Nil when the due day did not change.
    public static func message(from old: Date?, to new: Date?, now: Date, calendar: Calendar = .current) -> String? {
        switch (old, new) {
        case (nil, nil): return nil
        case let (a?, b?) where calendar.isDate(a, inSameDayAs: b): return nil
        case (_, nil): return "已移到收集箱"
        case let (_, due?):
            let today = calendar.startOfDay(for: now)
            if calendar.isDate(due, inSameDayAs: today) { return "已安排到今天" }
            let label = LeaveHint.dayLabel(due, calendar: calendar)
            return due < today ? "已安排到 \(label)，已逾期" : "已安排到 \(label)"
        }
    }
}
