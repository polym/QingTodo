import Foundation

/// A goal's tile color on the Goals tab (goal-progress DESIGN.md, Colors). The order is the
/// order of the color picker and of the default rotation.
public enum GoalColor: String, CaseIterable, Sendable {
    case mint, peach, lavender, sky, lemon, rose

    /// Accessibility label in the color picker.
    public var name: String {
        switch self {
        case .mint: "薄荷"
        case .peach: "蜜桃"
        case .lavender: "薰衣草"
        case .sky: "天蓝"
        case .lemon: "柠檬"
        case .rose: "玫瑰"
        }
    }

    /// Index into `ColorTokens.Light.goalColors` / `ColorTokens.Dark.goalColors`.
    public var index: Int { Self.allCases.firstIndex(of: self) ?? 0 }
}

public enum GoalPalette {
    /// Icon choices in the new goal sheet and the edit panel (6 × 3 grid).
    public static let icons = [
        "📚", "🏃", "💧", "🧘", "🎸", "✍️",
        "💰", "🥗", "😴", "🚴", "🧠", "🎨",
        "📷", "🌱", "🏊", "🧹", "💪", "🎯",
    ]

    /// Preselected color for a new goal: rotates with the number of goals already made.
    public static func defaultColor(existingGoalCount: Int) -> GoalColor {
        rotation(existingGoalCount)
    }

    /// The stored color, or one picked by creation order for goals made before colors
    /// existed. The picked color is only shown, never written back.
    public static func displayColor(stored: String?, creationIndex: Int) -> GoalColor {
        stored.flatMap(GoalColor.init(rawValue:)) ?? rotation(creationIndex)
    }

    /// Trimmed icon, nil when blank (no icon is shown).
    public static func icon(from input: String?) -> String? {
        guard let trimmed = input?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else { return nil }
        return trimmed
    }

    private static func rotation(_ n: Int) -> GoalColor {
        let all = GoalColor.allCases
        return all[((n % all.count) + all.count) % all.count]
    }
}
