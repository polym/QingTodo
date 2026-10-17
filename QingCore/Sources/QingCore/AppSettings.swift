import Foundation

public enum AppearanceMode: String, CaseIterable, Sendable {
    case system
    case light
    case dark

    /// Maps a persisted value, treating unknown values as `.system`.
    public init(storedValue: String) {
        self = AppearanceMode(rawValue: storedValue) ?? .system
    }
}

/// First day of the week, stored as a `Calendar` weekday number.
public enum WeekStart: Int, CaseIterable, Sendable {
    case monday = 2
    case sunday = 1

    public init(storedValue: Int) {
        self = WeekStart(rawValue: storedValue) ?? .monday
    }
}

/// Allowed minute ranges for each pomodoro phase in Settings.
public enum FocusLimits {
    public static func range(for phase: FocusPhase) -> ClosedRange<Int> {
        switch phase {
        case .focus: 5...90
        case .shortBreak: 1...30
        case .longBreak: 5...60
        }
    }

    public static func clamp(_ minutes: Int, for phase: FocusPhase) -> Int {
        let r = range(for: phase)
        return min(max(minutes, r.lowerBound), r.upperBound)
    }
}
