import Foundation
import QingCore
import SwiftData

/// Persistence operations for habits. Streak and date rules live in QingCore.
@MainActor
enum HabitStore {
    /// Creates a habit at the bottom of the list. Returns nil for a blank name.
    @discardableResult
    static func addHabit(named input: String, icon: String?, in context: ModelContext) throws -> Habit? {
        guard let name = HabitRules.name(from: input) else { return nil }
        let existing = try context.fetch(FetchDescriptor<Habit>())
        let habit = Habit(name: name, icon: icon, sortOrder: (existing.map(\.sortOrder).max() ?? -1) + 1)
        context.insert(habit)
        return habit
    }

    @discardableResult
    static func updateHabit(_ habit: Habit, name input: String, icon: String?) -> Bool {
        guard let name = HabitRules.name(from: input) else { return false }
        habit.name = name
        habit.icon = icon
        return true
    }

    /// Checks or unchecks `day`. Future days are refused. Keeps at most one check-in per day.
    @discardableResult
    static func toggle(_ habit: Habit, on day: Date, now: Date = .now, in context: ModelContext) -> Bool {
        guard HabitRules.canToggle(day, today: now) else { return false }
        let key = HabitDay.key(for: day)
        let matches = (habit.checkIns ?? []).filter { $0.day == key }
        if matches.isEmpty {
            let checkIn = HabitCheckIn(day: key)
            context.insert(checkIn)
            checkIn.habit = habit
        } else {
            // Detach first: a deleted object stays in the relationship until the
            // context processes changes, which would keep the day looking checked.
            habit.checkIns?.removeAll { $0.day == key }
            matches.forEach(context.delete)
        }
        return true
    }

    static func setArchived(_ habit: Habit, _ archived: Bool, at date: Date = .now) {
        habit.archivedAt = archived ? date : nil
    }

    static func trash(_ habit: Habit, at date: Date = .now) {
        guard habit.deletedAt == nil else { return }
        habit.deletedAt = date
    }

    static func restore(_ habit: Habit) {
        habit.deletedAt = nil
    }
}
