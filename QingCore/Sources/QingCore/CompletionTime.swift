import Foundation

/// Rules for the 完成时间 chips in the edit panel, which move a completed task's
/// completion time (docs/spec-completion-time.md). Every time they produce is in whole
/// minutes and never later than now.
public enum CompletionTime {
    /// The quick day chips. 选日期 covers every other day.
    public enum DayChip: CaseIterable, Sendable {
        case today
        case yesterday
        case dayBeforeYesterday

        public var title: String {
            switch self {
            case .today: "今天"
            case .yesterday: "昨天"
            case .dayBeforeYesterday: "前天"
            }
        }

        public var identifier: String {
            switch self {
            case .today: "today"
            case .yesterday: "yesterday"
            case .dayBeforeYesterday: "dayBeforeYesterday"
            }
        }

        var daysAgo: Int {
            switch self {
            case .today: 0
            case .yesterday: 1
            case .dayBeforeYesterday: 2
            }
        }

        /// Start of the chip's day.
        public func day(relativeTo now: Date, calendar: Calendar = .current) -> Date {
            let today = calendar.startOfDay(for: now)
            return calendar.date(byAdding: .day, value: -daysAgo, to: today) ?? today
        }
    }

    /// Plain completed tasks only. A generated task's time follows its check-in or goal.
    public static func canEdit(_ task: some TaskRecord) -> Bool {
        task.status == .completed && task.deletedAt == nil && !task.isGoal && !task.isGenerated
            && task.completedAt != nil
    }

    /// The chip of the day `completedAt` falls on, or nil when it is older (选日期 is
    /// selected then).
    public static func highlighted(for completedAt: Date, now: Date, calendar: Calendar = .current) -> DayChip? {
        DayChip.allCases.first { calendar.isDate(completedAt, inSameDayAs: $0.day(relativeTo: now, calendar: calendar)) }
    }

    /// `completedAt` moved to `day`, keeping its hour and minute. A time still to come
    /// today becomes now.
    public static func moving(_ completedAt: Date, toDay day: Date, now: Date, calendar: Calendar = .current) -> Date {
        min(TimeMove.moveDate(day: day, time: completedAt, calendar: calendar), wholeMinute(now, calendar: calendar))
    }

    /// `completedAt`'s day at the wheel's hour and minute; nil when that is later than now
    /// (the wheel shows `TimeMove.problem` and nothing is written).
    public static func setting(time: Date, on completedAt: Date, now: Date, calendar: Calendar = .current) -> Date? {
        let date = TimeMove.moveDate(day: completedAt, time: time, calendar: calendar)
        return date <= now ? date : nil
    }

    /// The hint after the edit panel closes, when the completion day left the day the page
    /// shows: today on Task Center, the selected day on the Calendar tab, nil for the Inbox,
    /// whose completed group is not split by day.
    public static func leaveHint(from old: Date, to new: Date, shownDay: Date?, now: Date, calendar: Calendar = .current) -> String? {
        guard let shownDay, calendar.isDate(old, inSameDayAs: shownDay), !calendar.isDate(new, inSameDayAs: shownDay)
        else { return nil }
        if calendar.isDate(new, inSameDayAs: now) { return "已改到今天完成" }
        return "已改到 \(LeaveHint.dayLabel(new, calendar: calendar))完成"
    }

    /// `date` without its seconds.
    static func wholeMinute(_ date: Date, calendar: Calendar) -> Date {
        calendar.dateInterval(of: .minute, for: date)?.start ?? date
    }
}
