import Foundation
import QingCore
import SwiftData

/// Persistence operations for ideas. Rules live in QingCore `IdeaRules`.
@MainActor
enum IdeaStore {
    /// Writes down a new pending idea. Returns nil for blank input.
    @discardableResult
    static func add(_ input: String, in context: ModelContext, now: Date = .now) -> Idea? {
        guard let text = QuickAdd.title(from: input) else { return nil }
        // Soft-deleted ideas count too, so an undone delete keeps its neighbor's color distinct.
        let existing = (try? context.fetchCount(FetchDescriptor<Idea>())) ?? 0
        let idea = Idea(text: text, createdAt: now)
        idea.colorRaw = GoalPalette.defaultColor(existingGoalCount: existing).rawValue
        context.insert(idea)
        return idea
    }
}
