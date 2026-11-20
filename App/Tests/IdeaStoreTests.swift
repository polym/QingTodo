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
}
