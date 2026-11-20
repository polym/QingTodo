import Foundation
import QingCore
import SwiftData
import Testing
@testable import QingTodo

@MainActor
struct IdeaStoreTests {
    let container: ModelContainer
    var context: ModelContext { container.mainContext }

    init() throws {
        container = try TaskStore.makeContainer(inMemory: true)
    }

    @Test func addTrimsTextAndStartsPending() throws {
        let idea = try #require(IdeaStore.add(" 买猫砂 ", in: context))
        #expect(idea.text == "买猫砂")
        #expect(idea.status == .pending)
        #expect(idea.task == nil)
    }

    @Test func blankInputAddsNothing() throws {
        #expect(IdeaStore.add("  \n ", in: context) == nil)
        #expect(try context.fetchCount(FetchDescriptor<Idea>()) == 0)
    }

    @Test func colorsRotateInPaletteOrderAndCountDeletedIdeas() throws {
        let first = try #require(IdeaStore.add("a", in: context))
        first.deletedAt = .now
        let second = try #require(IdeaStore.add("b", in: context))
        #expect(first.colorRaw == GoalColor.mint.rawValue)
        #expect(second.colorRaw == GoalColor.peach.rawValue)
    }

    @Test func ideasStayOutOfTheInbox() throws {
        IdeaStore.add("念头", in: context)
        let inbox = try TaskStore.ensureInbox(in: context)
        #expect((inbox.tasks ?? []).isEmpty)
        #expect(try context.fetchCount(FetchDescriptor<TaskItem>()) == 0)
    }

    @Test func emptyTrashAndExpiryPurgeDeletedIdeas() throws {
        let old = try #require(IdeaStore.add("old", in: context))
        let recent = try #require(IdeaStore.add("recent", in: context))
        let kept = try #require(IdeaStore.add("kept", in: context))
        old.deletedAt = Date.now.addingTimeInterval(-31 * 86_400)
        recent.deletedAt = .now
        try TaskStore.purgeExpired(in: context)
        #expect(try context.fetch(FetchDescriptor<Idea>()).map(\.text).sorted() == ["kept", "recent"])
        try TaskStore.emptyTrash(in: context)
        #expect(try context.fetch(FetchDescriptor<Idea>()).map(\.text) == ["kept"])
        #expect(kept.deletedAt == nil)
    }

    @Test func keepAndDeleteCanBeUndone() throws {
        let feedback = CompletionFeedback()
        let idea = try #require(IdeaStore.add("念头", in: context))
        feedback.keep(idea)
        #expect(idea.status == .kept)
        feedback.undo()
        #expect(idea.status == .pending)
        feedback.delete(idea)
        #expect(idea.deletedAt != nil)
        feedback.undo()
        #expect(idea.deletedAt == nil)
    }

    @Test func undoingRestoreOfAConvertedIdeaRelinksItsTask() throws {
        let feedback = CompletionFeedback()
        let inbox = try TaskStore.ensureInbox(in: context)
        let idea = try #require(IdeaStore.add("念头", in: context))
        let task = try #require(TaskStore.addTask(titled: "念头", to: inbox, in: context))
        idea.task = task
        idea.status = .converted

        feedback.restore(idea)
        #expect(idea.status == .pending)
        #expect(idea.task == nil)
        #expect(task.modelContext != nil, "Restoring keeps the generated task")
        feedback.undo()
        #expect(idea.status == .converted)
        #expect(idea.task?.id == task.id)
    }

    @Test func undoingRestoreAfterTheTaskWasPurgedLeavesNoLink() throws {
        let feedback = CompletionFeedback()
        let inbox = try TaskStore.ensureInbox(in: context)
        let idea = try #require(IdeaStore.add("念头", in: context))
        let task = try #require(TaskStore.addTask(titled: "念头", to: inbox, in: context))
        idea.task = task
        idea.status = .converted
        feedback.restore(idea)
        context.delete(task)
        try context.save()
        feedback.undo()
        #expect(idea.status == .converted)
        #expect(idea.task == nil)
    }

    // MARK: Convert to the Inbox

    @Test func convertAddsAnUndatedInboxTaskAndLinksIt() throws {
        let feedback = CompletionFeedback()
        let idea = try #require(IdeaStore.add("写一篇短文", in: context))
        feedback.convert(idea, in: context)
        let inbox = try TaskStore.ensureInbox(in: context)
        let shown = InboxQuery.openTasks(inbox.tasks ?? [], sort: .manual)
        #expect(shown.map(\.title) == ["写一篇短文"])
        #expect(shown.first?.dueDate == nil)
        #expect(shown.first?.priority == TaskPriority.none)
        #expect(idea.status == .converted)
        #expect(idea.task?.id == shown.first?.id)
    }

    @Test func undoingConvertDeletesTheTaskAndRestoresTheStatus() throws {
        let feedback = CompletionFeedback()
        let idea = try #require(IdeaStore.add("念头", in: context))
        idea.status = .kept
        feedback.convert(idea, in: context)
        feedback.undo()
        #expect(idea.status == .kept)
        #expect(idea.task == nil)
        #expect(try context.fetchCount(FetchDescriptor<TaskItem>()) == 0)
    }

    @Test func aConvertedIdeaIsNotConvertedTwiceButCanBeAfterRestore() throws {
        let feedback = CompletionFeedback()
        let idea = try #require(IdeaStore.add("念头", in: context))
        feedback.convert(idea, in: context)
        feedback.convert(idea, in: context)
        #expect(try context.fetchCount(FetchDescriptor<TaskItem>()) == 1)
        feedback.restore(idea)
        feedback.convert(idea, in: context)
        #expect(try context.fetchCount(FetchDescriptor<TaskItem>()) == 2, "Restoring keeps the first task")
        #expect(idea.status == .converted)
    }

    @Test func purgingTheTaskKeepsTheIdeaConvertedWithoutALink() throws {
        let feedback = CompletionFeedback()
        let idea = try #require(IdeaStore.add("念头", in: context))
        feedback.convert(idea, in: context)
        let task = try #require(idea.task)
        task.trash(at: .now)
        try TaskStore.emptyTrash(in: context)
        #expect(idea.status == .converted)
        #expect(idea.task == nil)
        #expect(!IdeaRules.canConvert(idea.status))
    }

    @Test func deletingAConvertedIdeaLeavesItsTask() throws {
        let feedback = CompletionFeedback()
        let idea = try #require(IdeaStore.add("念头", in: context))
        feedback.convert(idea, in: context)
        feedback.delete(idea)
        try TaskStore.emptyTrash(in: context)
        #expect(try context.fetchCount(FetchDescriptor<Idea>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<TaskItem>()) == 1)
    }
}
