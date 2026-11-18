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

    /// Pre-filled amount in the check-in sheet: the latest check-in's, or 1.
    public static func defaultAmount(_ checkIns: some Sequence<some CheckInRecord>) -> Int {
        visible(checkIns).last?.amount ?? 1
    }

    public static func amount(from input: String) -> Int? {
        GoalRules.target(from: input)
    }

    /// Title of the completed task a check-in adds to today, e.g. "跑步 +5".
    public static func generatedTitle(goal: String, amount: Int) -> String {
        "\(goal) +\(amount)"
    }

    /// Undo toast after a check-in, e.g. "已打卡 读书 +5".
    public static func toastMessage(goal: String, amount: Int) -> String {
        "已打卡 \(goal) +\(amount)"
    }

    /// One-tap amounts in the check-in sheet.
    public static let quickAmounts = [1, 5, 10, 20]

    /// What a check-in would do, shown in the sheet before confirming.
    public static func preview(done: Int, amount: Int, target: Int) -> String {
        let after = done + amount
        let result = after >= target ? "达成目标" : "还差 \(target - after)"
        return "打卡后 \(done) → \(after)，\(result)"
    }

    public static func buttonTitle(amount: Int) -> String {
        "打卡 +\(amount)"
    }

    /// The check-in that takes the total from below the target to at or past it. Later
    /// check-ins do not cross again; undoing and checking in again does.
    public static func crossesTarget(before: Int, amount: Int, target: Int) -> Bool {
        target > 0 && before < target && before + amount >= target
    }

    /// Calendar days from the goal's creation to now, counting both ends.
    public static func daysTaken(from start: Date, to end: Date, calendar: Calendar = .current) -> Int {
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: start), to: calendar.startOfDay(for: end)).day ?? 0
        return max(days, 0) + 1
    }

    public static func celebrationSubtitle(progress: GoalProgress, days: Int) -> String {
        "\(progress.done) / \(progress.total)，用了 \(days) 天"
    }

    /// VoiceOver announcement after a check-in, with the new total.
    public static func announcement(amount: Int, total: Int) -> String {
        "已打卡 \(amount)，共 \(total)"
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
