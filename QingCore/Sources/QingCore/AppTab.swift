/// Top-level modules shown in the floating tab bar, in display order.
/// Focus and Habits have no tab for now; their data and views are kept.
public enum AppTab: String, CaseIterable, Sendable {
    case calendar
    case tasks
    case goals
    case ideas

    /// The tab selected on first launch.
    public static let initial: AppTab = .tasks
}
