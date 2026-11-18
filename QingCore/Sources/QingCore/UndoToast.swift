import Foundation

/// A transient "done · undo" message. Each toast has its own id so a newer toast
/// is not dismissed by an older one's timer.
public struct UndoToast: Equatable, Sendable, Identifiable {
    public static let duration: TimeInterval = 3
    /// Leave hints have no action and go away sooner.
    public static let hintDuration: TimeInterval = 2
    /// While VoiceOver or Switch Control runs (WCAG 2.2.1 asks for at least 10x longer).
    public static let assistedDuration: TimeInterval = 30

    public let id: UUID
    public let message: String
    public let expiresAt: Date

    public init(message: String, now: Date, duration: TimeInterval = Self.duration, id: UUID = UUID()) {
        self.id = id
        self.message = message
        self.expiresAt = now.addingTimeInterval(duration)
    }

    public func isExpired(at date: Date) -> Bool {
        date >= expiresAt
    }
}
