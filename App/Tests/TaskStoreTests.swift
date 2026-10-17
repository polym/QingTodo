import QingCore
import SwiftData
import Testing
@testable import QingTodo

@MainActor
struct TaskStoreTests {
    let container: ModelContainer
    var context: ModelContext { container.mainContext }

    init() throws {
        container = try TaskStore.makeContainer(inMemory: true)
    }

    @Test func ensureInboxCreatesItOnce() throws {
        let first = try TaskStore.ensureInbox(in: context)
        let second = try TaskStore.ensureInbox(in: context)
        #expect(first.id == second.id)
        #expect(try context.fetchCount(FetchDescriptor<TaskList>()) == 1)
        #expect(first.kind == .inbox)
    }

    @Test func addTaskAppendsToBottomOfList() throws {
        let inbox = try TaskStore.ensureInbox(in: context)
        TaskStore.addTask(titled: "a", to: inbox, in: context)
        let b = TaskStore.addTask(titled: " b ", to: inbox, in: context)
        #expect(b?.title == "b")
        #expect(b?.sortOrder == 1)
        #expect(TaskQueries.openCount(inbox.tasks ?? []) == 2)
    }

    @Test func blankInputAddsNothing() throws {
        let inbox = try TaskStore.ensureInbox(in: context)
        #expect(TaskStore.addTask(titled: "  ", to: inbox, in: context) == nil)
        #expect(inbox.tasks?.isEmpty ?? true)
    }

    @Test func completingUpdatesCountAndUndoRestoresIt() throws {
        let inbox = try TaskStore.ensureInbox(in: context)
        let task = try #require(TaskStore.addTask(titled: "a", to: inbox, in: context))
        task.complete(at: .now)
        #expect(TaskQueries.openCount(inbox.tasks ?? []) == 0)
        task.reopen()
        #expect(TaskQueries.openCount(inbox.tasks ?? []) == 1)
    }
}
