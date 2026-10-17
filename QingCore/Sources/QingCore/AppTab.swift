/// Top-level modules shown in the floating tab bar, in display order.
public enum AppTab: String, CaseIterable, Sendable {
    case tasks
    case calendar
    case focus
    case habits
    case more

    /// The tab selected on first launch.
    public static let initial: AppTab = .tasks
}
