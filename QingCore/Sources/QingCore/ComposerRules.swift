import Foundation

extension QuickDate {
    /// The date chip shown as selected for `due`: `.none` when there is no date, nil for a
    /// date no preset matches. When next Monday is tomorrow only "tomorrow" is highlighted.
    public static func highlighted(for due: Date?, now: Date, calendar: Calendar = .current) -> QuickDate? {
        guard let due else { return QuickDate.none }
        for preset in [QuickDate.today, .tomorrow, .nextMonday] {
            if let day = preset.date(relativeTo: now, calendar: calendar), calendar.isDate(due, inSameDayAs: day) {
                return preset
            }
        }
        return nil
    }

    /// The due date after tapping this chip: its day, or no date if it was already selected.
    public func toggled(current: Date?, now: Date, calendar: Calendar = .current) -> Date? {
        let target = date(relativeTo: now, calendar: calendar)
        guard let current, let target else { return target }
        return calendar.isDate(current, inSameDayAs: target) ? nil : target
    }
}

/// Rules for the bottom composer bar (task-page EXPERIENCE.md, Component Patterns).
public enum ComposerRules {
    /// New tasks in the task center are due today; Inbox tasks have no date.
    public static func defaultDue(on page: TaskPage, now: Date, calendar: Calendar = .current) -> Date? {
        page == .taskCenter ? calendar.startOfDay(for: now) : nil
    }

    /// VoiceOver announcement after a task was added: "已添加：买牛奶，今天".
    public static func addedAnnouncement(title: String, due: Date?, now: Date, calendar: Calendar = .current) -> String {
        guard let due else { return "已添加：\(title)" }
        let today = calendar.startOfDay(for: now)
        let day: String
        if calendar.isDate(due, inSameDayAs: today) {
            day = "今天"
        } else if let tomorrow = calendar.date(byAdding: .day, value: 1, to: today), calendar.isDate(due, inSameDayAs: tomorrow) {
            day = "明天"
        } else {
            day = LeaveHint.dayLabel(due, calendar: calendar)
        }
        return "已添加：\(title)，\(day)"
    }
}
