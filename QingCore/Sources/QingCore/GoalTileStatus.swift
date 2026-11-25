import Foundation

/// The text and state of a goal tile (palette DESIGN.md goal-tile): what is left, this week's
/// gain or "checked in today", and whether the goal is near or past its total.
public struct GoalTileStatus: Equatable, Sendable {
    /// "还差 55 页", or "做到了" once reached.
    public let remaining: String
    /// "今天已打卡" after a check-in today, else "本周 +12" / "本周还没打卡".
    public let second: String
    public let isCheckedToday: Bool
    /// At most a fifth of the total left, not yet reached.
    public let isNear: Bool
    public let isReached: Bool

    public init(progress: GoalProgress, checkIns: [(date: Date, amount: Int)], now: Date,
                firstWeekday: Int, calendar: Calendar = .current) {
        isReached = progress.isReached
        let left = progress.total - progress.done
        isNear = !isReached && progress.total > 0 && left * 5 <= progress.total
        remaining = isReached ? "做到了" : "还差 \(CheckInRules.quantity(left, unit: progress.unit))"
        isCheckedToday = checkIns.contains { calendar.isDate($0.date, inSameDayAs: now) }
        var week = calendar
        week.firstWeekday = firstWeekday
        let start = week.dateInterval(of: .weekOfYear, for: now)?.start ?? now
        let gain = checkIns.filter { $0.date >= start && $0.date <= now }.reduce(0) { $0 + $1.amount }
        second = isCheckedToday ? "今天已打卡" : (gain > 0 ? "本周 +\(gain)" : "本周还没打卡")
    }

}
