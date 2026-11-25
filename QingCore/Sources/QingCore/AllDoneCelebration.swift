import Foundation

/// "今天的事都做完了" (palette EXPERIENCE.md): shown when the last open task of today is
/// completed, at most once a day, so undoing and completing it again does not repeat it.
public enum AllDoneCelebration {
    public static func shouldShow(remainingBefore: Int, remainingAfter: Int, lastShown: Date?, now: Date,
                                  calendar: Calendar = .current) -> Bool {
        guard remainingBefore > 0, remainingAfter == 0 else { return false }
        return lastShown.map { !calendar.isDate($0, inSameDayAs: now) } ?? true
    }
}
