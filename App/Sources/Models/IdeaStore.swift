import Foundation
import QingCore
import SwiftData
import SwiftUI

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

/// Idea actions from the action sheet and the note's VoiceOver actions, each with undo.
extension CompletionFeedback {
    func keep(_ idea: Idea) {
        guard withAnimation(.default, { idea.apply(.keep) }) else { return }
        show("已留着") { idea.status = .pending }
    }

    /// Back to pending. A converted idea lets go of its task, which stays in the Inbox; undo
    /// links it again if the task still exists.
    func restore(_ idea: Idea) {
        let previous = idea.status
        let task = idea.task
        guard withAnimation(.default, { idea.apply(.restore) }) else { return }
        idea.task = nil
        show("已改回待整理") {
            idea.status = previous
            if let task, task.modelContext != nil { idea.task = task }
        }
    }

    func delete(_ idea: Idea) {
        withAnimation { idea.deletedAt = .now }
        show("已删除") { idea.deletedAt = nil }
    }
}
