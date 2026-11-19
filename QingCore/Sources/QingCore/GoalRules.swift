import Foundation

/// Whether a `TaskItem` is a regular task or a goal on the Goals tab.
public enum TaskKind: String, Codable, Sendable {
    case task
    case goal
}

/// A goal is either a counter (a target total reached by check-ins) or a checklist.
/// The type is chosen at creation and never changes.
public enum GoalType: String, Codable, Sendable, CaseIterable {
    case counter
    case checklist
}

/// Progress shown on goal rows and in goal detail, e.g. "45/100".
public struct GoalProgress: Equatable, Sendable {
    public let done: Int
    public let total: Int
    /// "本", "公里"; checklists count "项". Nil shows bare numbers.
    public let unit: String?

    public init(done: Int, total: Int, unit: String? = nil) {
        self.done = done
        self.total = total
        self.unit = unit
    }

    public init(_ subtasks: SubtaskProgress) {
        self.init(done: subtasks.done, total: subtasks.total, unit: "项")
    }

    /// Bar fill in 0...1; going past the target keeps the bar full.
    public var fraction: Double {
        guard total > 0 else { return 0 }
        return min(Double(done) / Double(total), 1)
    }

    public var text: String { "\(done)/\(total)" }
    /// "45 / 100 本".
    public var amountText: String { "\(done) / \(CheckInRules.quantity(total, unit: unit))" }
    /// At or past the total (a goal with no total is never reached).
    public var isReached: Bool { total > 0 && done >= total }
    /// "还差 55", "已达成" or "超出 1".
    public var statusText: String {
        if done < total { return "还差 \(CheckInRules.quantity(total - done, unit: unit))" }
        return done == total ? "已达成" : "超出 \(CheckInRules.quantity(done - total, unit: unit))"
    }
    public var accessibilityText: String {
        "已完成 \(CheckInRules.quantity(done, unit: unit))，目标 \(CheckInRules.quantity(total, unit: unit))"
    }
}

public enum GoalRules {
    public static func name(from input: String) -> String? {
        QuickAdd.title(from: input)
    }

    /// A counter's unit: trimmed, at most four characters, nil when blank.
    public static func unit(from input: String) -> String? {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : String(trimmed.prefix(4))
    }

    /// A counter target: a positive whole number.
    public static func target(from input: String) -> Int? {
        guard let value = Int(input.trimmingCharacters(in: .whitespaces)), value > 0 else { return nil }
        return value
    }

    public static func canCreate(name: String, type: GoalType, targetInput: String) -> Bool {
        guard self.name(from: name) != nil else { return false }
        return type == .checklist || target(from: targetInput) != nil
    }

    /// Goals in progress, in manual order.
    public static func active<T: TaskRecord>(_ tasks: some Sequence<T>) -> [T] {
        TaskQueries.openTasks(tasks.filter(\.isGoal))
    }

    /// Finished goals, most recently completed first.
    public static func completed<T: TaskRecord>(_ tasks: some Sequence<T>) -> [T] {
        TaskQueries.completedTasks(tasks.filter(\.isGoal))
    }

    /// Only checklist goals add a completed task when finished; counter goals already
    /// added one per check-in.
    public static func generatesTaskOnCompletion(_ type: GoalType) -> Bool {
        type == .checklist
    }

    /// Offer to finish an open goal that reached its total: every checklist item checked,
    /// or a counter at or past its target. Goals never finish on their own.
    public static func suggestsCompletion(_ goal: some TaskRecord, progress: GoalProgress) -> Bool {
        goal.isActiveOpen && progress.isReached
    }
}
