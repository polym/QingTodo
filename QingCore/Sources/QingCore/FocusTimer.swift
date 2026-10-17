import Foundation

public enum FocusPhase: String, Codable, Sendable {
    case focus
    case shortBreak
    case longBreak
}

public struct FocusConfig: Equatable, Sendable {
    public var focusMinutes: Int
    public var shortBreakMinutes: Int
    public var longBreakMinutes: Int
    /// A long break follows every N-th completed focus.
    public var longBreakEvery: Int

    public static let standard = FocusConfig(focusMinutes: 25, shortBreakMinutes: 5, longBreakMinutes: 15, longBreakEvery: 4)

    public init(focusMinutes: Int, shortBreakMinutes: Int, longBreakMinutes: Int, longBreakEvery: Int = 4) {
        self.focusMinutes = focusMinutes
        self.shortBreakMinutes = shortBreakMinutes
        self.longBreakMinutes = longBreakMinutes
        self.longBreakEvery = max(longBreakEvery, 1)
    }

    public func duration(of phase: FocusPhase) -> TimeInterval {
        let minutes = switch phase {
        case .focus: focusMinutes
        case .shortBreak: shortBreakMinutes
        case .longBreak: longBreakMinutes
        }
        return TimeInterval(max(minutes, 1) * 60)
    }
}

/// A phase that ran to completion.
public struct FocusCompletion: Equatable, Sendable {
    public let phase: FocusPhase
    public let startedAt: Date
    public let endedAt: Date

    public var durationSeconds: Int { Int(endedAt.timeIntervalSince(startedAt).rounded()) }
}

/// Pomodoro state machine. Time is derived from an end timestamp, so the timer stays
/// correct across backgrounding and relaunch as long as this value is persisted.
public struct FocusTimer: Codable, Equatable, Sendable {
    public enum State: String, Codable, Sendable {
        case idle
        case running
        case paused
    }

    public private(set) var phase: FocusPhase
    public private(set) var state: State = .idle
    /// Number of focus phases completed, used to schedule long breaks.
    public private(set) var completedFocusCount = 0

    private var endsAt: Date?
    private var pausedRemaining: TimeInterval?
    /// When the current phase was first started, kept across pause and resume.
    private var startedAt: Date?

    public init(phase: FocusPhase = .focus) {
        self.phase = phase
    }

    /// When the running phase ends; nil while idle or paused.
    public var endDate: Date? { state == .running ? endsAt : nil }

    /// Starts an idle phase or resumes a paused one.
    public mutating func start(at now: Date, config: FocusConfig) {
        switch state {
        case .idle:
            endsAt = now.addingTimeInterval(config.duration(of: phase))
            startedAt = now
        case .paused:
            endsAt = now.addingTimeInterval(pausedRemaining ?? config.duration(of: phase))
        case .running:
            return
        }
        pausedRemaining = nil
        state = .running
    }

    public mutating func pause(at now: Date) {
        guard state == .running, let endsAt else { return }
        pausedRemaining = max(endsAt.timeIntervalSince(now), 0)
        self.endsAt = nil
        state = .paused
    }

    /// Stops the current phase without recording it.
    public mutating func abandon() {
        reset()
    }

    /// Leaves a break early and goes back to focus.
    public mutating func skip() {
        guard phase != .focus else { return }
        phase = .focus
        reset()
    }

    public func remaining(at now: Date, config: FocusConfig) -> TimeInterval {
        switch state {
        case .running: max((endsAt ?? now).timeIntervalSince(now), 0)
        case .paused: pausedRemaining ?? config.duration(of: phase)
        case .idle: config.duration(of: phase)
        }
    }

    /// Call periodically. When the running phase has ended, advances to the next phase
    /// and returns the completed one exactly once.
    public mutating func tick(at now: Date, config: FocusConfig) -> FocusCompletion? {
        guard state == .running, let endsAt, now >= endsAt else { return nil }
        let completion = FocusCompletion(
            phase: phase,
            startedAt: startedAt ?? endsAt.addingTimeInterval(-config.duration(of: phase)),
            endedAt: endsAt
        )
        if phase == .focus {
            completedFocusCount += 1
            phase = completedFocusCount % config.longBreakEvery == 0 ? .longBreak : .shortBreak
        } else {
            phase = .focus
        }
        reset()
        return completion
    }

    private mutating func reset() {
        state = .idle
        endsAt = nil
        pausedRemaining = nil
        startedAt = nil
    }
}
