import Foundation

/// How a counter goal gains progress: manual check-ins, or one check-in per finished focus
/// (in minutes). Chosen at creation and never changes.
public enum GoalMeasure: String, Codable, Sendable {
    case manual
    case focus

    /// Unit of every focus-measured goal.
    public static let focusUnit = "分钟"

    /// Old goals have no stored value and count by hand.
    public init(storedValue: String?) {
        self = storedValue.flatMap(GoalMeasure.init(rawValue:)) ?? .manual
    }
}

/// What a focus session counts toward: a task, or a focus-measured goal.
public struct FocusTarget: Codable, Equatable, Sendable {
    public enum Kind: String, Codable, Sendable {
        case task
        case goal
    }

    public let kind: Kind
    public let id: UUID

    public init(kind: Kind, id: UUID) {
        self.kind = kind
        self.id = id
    }
}

public enum FocusRules {
    /// Minutes a finished focus adds to its goal; never zero.
    public static func checkInMinutes(durationSeconds: Int) -> Int {
        max(Int((Double(durationSeconds) / 60).rounded()), 1)
    }

    /// Only open counter goals measured by focus offer "开始专注".
    public static func canFocus(isActiveOpen: Bool, type: GoalType?, measure: GoalMeasure) -> Bool {
        isActiveOpen && type == .counter && measure == .focus
    }

    /// "还差约 18 个番茄", nil once the total is reached.
    public static func remainingText(minutesLeft: Int, focusMinutes: Int) -> String? {
        guard minutesLeft > 0 else { return nil }
        let per = max(focusMinutes, 1)
        return "还差约 \((minutesLeft + per - 1) / per) 个番茄"
    }

    /// Shown under the timer before the focus ends. `goalMinutes` is nil for a task.
    public static func outcomeText(target: String, goalMinutes: Int?) -> String {
        if let goalMinutes { return "完成后「\(target)」+\(goalMinutes) 分钟" }
        return "完成后记到「\(target)」"
    }

    /// Shown once the focus is recorded.
    public static func resultText(target: String, goalMinutes: Int?) -> String {
        if let goalMinutes { return "完成一个番茄，「\(target)」+\(goalMinutes) 分钟" }
        return "完成一个番茄，已记到「\(target)」"
    }

    /// Shown when the goal was finished or reopened elsewhere while the focus ran.
    public static func notCountedText(target: String) -> String {
        "完成一个番茄，「\(target)」已经不在进行中，没有计入"
    }
}
