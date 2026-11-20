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

extension IdeaStore {
    /// Turns an idea into an undated task at the bottom of the Inbox. Returns nil when the
    /// idea is already converted; a converted idea moved back to pending gets a second task.
    @discardableResult
    static func convert(_ idea: Idea, in context: ModelContext) -> TaskItem? {
        guard IdeaRules.canConvert(idea.status),
              let inbox = try? TaskStore.ensureInbox(in: context),
              let task = TaskStore.addTask(titled: idea.text, to: inbox, in: context) else { return nil }
        idea.apply(.convert)
        idea.task = task
        return task
    }
}

extension CompletionFeedback {
    /// Undo deletes the just-made task outright, like undoing a check-in: it never existed
    /// long enough to need the trash (ADR 0002).
    func convert(_ idea: Idea, in context: ModelContext) {
        let previous = idea.status
        guard let task = withAnimation(.default, { IdeaStore.convert(idea, in: context) }) else { return }
        show("已转入收集箱") {
            idea.task = nil
            idea.status = previous
            context.delete(task)
        }
    }
}
