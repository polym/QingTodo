import ActivityKit
import AppIntents
import Foundation

/// The focus session on the lock screen and in the Dynamic Island. Compiled into the app,
/// which starts and updates it, and the widget extension, which draws it.
struct FocusActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var phaseTitle: String
        var isFocus: Bool
        /// End of the running phase; nil while paused.
        var endsAt: Date?
        /// Time left while paused.
        var pausedRemaining: TimeInterval?
        /// Full length of the phase, for the progress bar.
        var duration: TimeInterval
    }

    var targetID: UUID
    var title: String
    var icon: String?
    /// Goal color, or lime for a task (0xRRGGBB): the card's side strip and goal bar.
    var tint: UInt32
    /// "完成后「学英语」+25 分钟".
    var outcome: String
    /// Minutes one focus adds to a goal.
    var focusMinutes: Int
    /// Goal minutes before this focus and the goal's total; nil for a task.
    var goalDone: Int?
    var goalTotal: Int?
    /// For a task: which tomato this is (1 for the first).
    var sessionNumber: Int?
}

/// What the lock screen buttons ask for.
enum FocusIntentAction: Sendable {
    case pause, resume, abandon, skipBreak
}

/// Hands lock screen button taps to the app's focus controller. The app sets `perform` at
/// launch; Live Activity intents always run in the app's process (launched in the background
/// if needed), so the extension, which also compiles these intents, never needs it.
@MainActor
enum FocusIntentBridge {
    static var perform: ((FocusIntentAction) -> Void)?
}

struct PauseFocusIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "暂停专注"
    static let isDiscoverable = false

    @MainActor
    func perform() async throws -> some IntentResult {
        FocusIntentBridge.perform?(.pause)
        return .result()
    }
}

struct ResumeFocusIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "继续专注"
    static let isDiscoverable = false

    @MainActor
    func perform() async throws -> some IntentResult {
        FocusIntentBridge.perform?(.resume)
        return .result()
    }
}

struct SkipBreakIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "跳过休息"
    static let isDiscoverable = false

    @MainActor
    func perform() async throws -> some IntentResult {
        FocusIntentBridge.perform?(.skipBreak)
        return .result()
    }
}

struct AbandonFocusIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "放弃专注"
    static let isDiscoverable = false

    @MainActor
    func perform() async throws -> some IntentResult {
        FocusIntentBridge.perform?(.abandon)
        return .result()
    }
}
