import Foundation

/// One check-in of a counter goal. Undoing a check-in soft-deletes it so the undo toast
/// can bring it back; expired ones are purged like other soft-deleted records.
public protocol CheckInRecord: AnyObject {
    var amount: Int { get }
    var createdAt: Date { get }
    var deletedAt: Date? { get set }
}

/// A row of the check-in log: the amount and how it moved the total.
public struct CheckInLogEntry<C: CheckInRecord> {
    public let record: C
    public let before: Int
    public var amount: Int { record.amount }
    public var after: Int { before + record.amount }
}

/// One calendar day's check-in total.
public struct DayTotal: Equatable, Sendable {
    public let day: Date
    public let total: Int
}

/// A day of the check-in log: its total and its entries, newest first.
public struct DayLog<C: CheckInRecord> {
    public let day: Date
    public let total: Int
    public let entries: [CheckInLogEntry<C>]
}

/// How fast a counter goal moves: the daily average since the first check-in, and when the
/// goal would be reached at that rate (only when there is enough history to say).
public struct CheckInPace: Equatable, Sendable {
    /// Rounded to one decimal.
    public let dailyAverage: Double
    public let projectedDate: Date?

    public func averageText(unit: String?) -> String {
        let value = String(format: "%.1f", dailyAverage)
        return "日均 " + (unit.map { "\(value) \($0)" } ?? value)
    }
}

public enum CheckInRules {
    public static func visible<C: CheckInRecord>(_ checkIns: some Sequence<C>) -> [C] {
        checkIns.filter { $0.deletedAt == nil }.sorted { $0.createdAt < $1.createdAt }
    }

    public static func total(_ checkIns: some Sequence<some CheckInRecord>) -> Int {
        checkIns.reduce(0) { $0 + ($1.deletedAt == nil ? $1.amount : 0) }
    }

    public static func progress(_ checkIns: some Sequence<some CheckInRecord>, target: Int) -> GoalProgress {
        GoalProgress(done: total(checkIns), total: target)
    }

    /// Newest first, each with the total before and after it.
    public static func log<C: CheckInRecord>(_ checkIns: some Sequence<C>) -> [CheckInLogEntry<C>] {
        var running = 0
        var entries: [CheckInLogEntry<C>] = []
        for checkIn in visible(checkIns) {
            entries.append(CheckInLogEntry(record: checkIn, before: running))
            running += checkIn.amount
        }
        return entries.reversed()
    }

    /// The last `days` calendar days ending today, oldest first, with each day's total.
    public static func dailyTotals(
        _ checkIns: some Sequence<some CheckInRecord>, days: Int = 7, now: Date, calendar: Calendar = .current
    ) -> [DayTotal] {
        let today = calendar.startOfDay(for: now)
        var totals: [Date: Int] = [:]
        for checkIn in checkIns where checkIn.deletedAt == nil {
            totals[calendar.startOfDay(for: checkIn.createdAt), default: 0] += checkIn.amount
        }
        return (0..<days).reversed().compactMap { offset in
            calendar.date(byAdding: .day, value: -offset, to: today).map { DayTotal(day: $0, total: totals[$0] ?? 0) }
        }
    }

    /// The log grouped by calendar day, newest day first.
    public static func logByDay<C: CheckInRecord>(_ checkIns: some Sequence<C>, calendar: Calendar = .current) -> [DayLog<C>] {
        var groups: [DayLog<C>] = []
        for entry in log(checkIns) {
            let day = calendar.startOfDay(for: entry.record.createdAt)
            if let last = groups.last, last.day == day {
                groups[groups.count - 1] = DayLog(day: day, total: last.total + entry.amount, entries: last.entries + [entry])
            } else {
                groups.append(DayLog(day: day, total: entry.amount, entries: [entry]))
            }
        }
        return groups
    }

    /// Nil without check-ins. The projection needs check-ins on at least three days and an
    /// open goal still short of its target.
    public static func pace(
        _ checkIns: some Sequence<some CheckInRecord>, target: Int, isOpen: Bool, now: Date, calendar: Calendar = .current
    ) -> CheckInPace? {
        let live = visible(checkIns)
        guard let first = live.first else { return nil }
        let total = live.reduce(0) { $0 + $1.amount }
        let days = daysTaken(from: first.createdAt, to: now, calendar: calendar)
        let average = Double(total) / Double(days)
        let activeDays = Set(live.map { calendar.startOfDay(for: $0.createdAt) }).count
        var projected: Date?
        if isOpen, activeDays >= 3, total < target, average > 0 {
            let more = Int((Double(target - total) / average).rounded(.up))
            projected = calendar.date(byAdding: .day, value: more, to: calendar.startOfDay(for: now))
        }
        return CheckInPace(dailyAverage: (average * 10).rounded() / 10, projectedDate: projected)
    }

    /// Pre-filled amount in the check-in sheet: the latest check-in's, or 1.
    public static func defaultAmount(_ checkIns: some Sequence<some CheckInRecord>) -> Int {
        visible(checkIns).last?.amount ?? 1
    }

    public static func amount(from input: String) -> Int? {
        GoalRules.target(from: input)
    }

    /// "5 本", or "5" without a unit.
    public static func quantity(_ value: Int, unit: String?) -> String {
        unit.map { "\(value) \($0)" } ?? "\(value)"
    }

    /// Title of the completed task a check-in adds to today, e.g. "跑步 +5 公里".
    public static func generatedTitle(goal: String, amount: Int, unit: String? = nil) -> String {
        "\(goal) +\(quantity(amount, unit: unit))"
    }

    /// Undo toast after a check-in, e.g. "已打卡 读书 +5 本".
    public static func toastMessage(goal: String, amount: Int, unit: String? = nil) -> String {
        "已打卡 \(goal) +\(quantity(amount, unit: unit))"
    }

    /// One-tap amounts in the check-in sheet.
    public static let quickAmounts = [1, 5, 10, 20]

    /// What a check-in would do, shown in the sheet before confirming.
    public static func preview(done: Int, amount: Int, target: Int, unit: String? = nil) -> String {
        let after = done + amount
        let result = after >= target ? "达成目标" : "还差 \(quantity(target - after, unit: unit))"
        return "打卡后 \(done) → \(quantity(after, unit: unit))，\(result)"
    }

    public static func buttonTitle(amount: Int, unit: String? = nil) -> String {
        "打卡 +\(quantity(amount, unit: unit))"
    }

    /// The check-in that takes the total from below the target to at or past it. Later
    /// check-ins do not cross again; undoing and checking in again does.
    public static func crossesTarget(before: Int, amount: Int, target: Int) -> Bool {
        target > 0 && before < target && before + amount >= target
    }

    /// Whether a check-in's time can be changed. Focus-measured check-ins stand for real
    /// focus sessions, so they keep their time.
    public static func canMoveTime(_ checkIn: some CheckInRecord, measure: GoalMeasure) -> Bool {
        checkIn.deletedAt == nil && measure != .focus
    }

    /// When a check-in may be moved to: from the start of the goal's creation day to now,
    /// or to the goal's completion when it is finished.
    /// The whole past is open, so history from before the goal was created can be
    /// backfilled. The upper bound is "now", or the goal's completion when it is finished.
    public static func timeRange(completedAt: Date?, now: Date) -> ClosedRange<Date> {
        Date.distantPast...min(now, completedAt ?? now)
    }

    /// The time-sheet's day and wheel time combined: `day`'s date at `time`'s hour and
    /// minute, whole minutes. A time the day skips (a spring-forward gap) becomes the next
    /// valid time.
    public static func moveDate(day: Date, time: Date, calendar: Calendar = .current) -> Date {
        let parts = calendar.dateComponents([.hour, .minute], from: time)
        return calendar.date(bySettingHour: parts.hour ?? 0, minute: parts.minute ?? 0, second: 0, of: day) ?? day
    }

    /// "今天", "昨天" or "前天"; nil for other days, which show their date instead.
    public static func dayWord(_ date: Date, now: Date, calendar: Calendar = .current) -> String? {
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: date), to: calendar.startOfDay(for: now)).day
        switch days {
        case 0: return "今天"
        case 1: return "昨天"
        case 2: return "前天"
        default: return nil
        }
    }

    /// Why a check-in cannot move to `date`, shown above the time-sheet's button; nil when
    /// it can (see `timeRange`).
    public static func moveProblem(_ date: Date, completedAt: Date?, now: Date, calendar: Calendar = .current) -> String? {
        guard !timeRange(completedAt: completedAt, now: now).contains(date) else { return nil }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        if let completedAt, completedAt < now {
            formatter.dateFormat = "M月d日 HH:mm"
            return "晚于完成时间（\(formatter.string(from: completedAt))），请选更早的时间"
        }
        formatter.dateFormat = "HH:mm"
        return "晚于现在（\(formatter.string(from: now))），请选更早的时间"
    }

    /// The time-sheet's save button: "改到 今天 08:00", or "改到 11月25日 22:00" for older
    /// days (no weekday, unlike the 日期 row).
    public static func moveButtonTitle(_ date: Date, now: Date, calendar: Calendar = .current) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.dateFormat = "HH:mm"
        let time = formatter.string(from: date)
        formatter.dateFormat = "M月d日"
        return "改到 \(dayWord(date, now: now, calendar: calendar) ?? formatter.string(from: date)) \(time)"
    }

    /// Calendar days from the goal's creation to now, counting both ends.
    public static func daysTaken(from start: Date, to end: Date, calendar: Calendar = .current) -> Int {
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: start), to: calendar.startOfDay(for: end)).day ?? 0
        return max(days, 0) + 1
    }

    public static func celebrationSubtitle(progress: GoalProgress, days: Int) -> String {
        "\(progress.amountText)，用了 \(days) 天"
    }

    /// VoiceOver announcement after a check-in, with the new total.
    public static func announcement(amount: Int, total: Int, unit: String? = nil) -> String {
        "已打卡 \(quantity(amount, unit: unit))，共 \(quantity(total, unit: unit))"
    }
}

extension CheckInRecord {
    public func softDelete(at date: Date) {
        deletedAt = date
    }

    public func restore() {
        deletedAt = nil
    }
}
