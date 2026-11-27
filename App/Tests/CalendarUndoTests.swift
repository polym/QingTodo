import Foundation
import QingCore
import SwiftData
import Testing
@testable import QingTodo

/// Undo from the calendar entry sheet must put an entry back on the day it was done.
@MainActor
struct CalendarUndoTests {
    let container: ModelContainer
    var context: ModelContext { container.mainContext }
    let past = Date.now.addingTimeInterval(-3 * 24 * 3600)

    init() throws {
        container = try TaskStore.makeContainer(inMemory: true)
    }

    @Test func markingNotDoneThenUndoRestoresCompletionTime() throws {
        let inbox = try TaskStore.ensureInbox(in: context)
        let task = try #require(TaskStore.addTask(titled: "交物业费", to: inbox, in: context))
        task.complete(at: past)
        let feedback = CompletionFeedback()

        feedback.reopen(task)
        #expect(task.status == .open)
        #expect(task.completedAt == nil)
        #expect(feedback.toast?.message == "已标记为未完成")

        feedback.undo()
        #expect(task.status == .completed)
        #expect(task.completedAt == past)
    }

    /// The edit panel's checkbox: unchecking and checking again leaves the entry on its day.
    @Test func checkingAgainKeepsTheOriginalCompletionTime() throws {
        let inbox = try TaskStore.ensureInbox(in: context)
        let task = try #require(TaskStore.addTask(titled: "交水电费", to: inbox, in: context))
        task.complete(at: past)
        let feedback = CompletionFeedback()

        feedback.reopen(task)
        feedback.complete(task, at: past)
        #expect(task.status == .completed)
        #expect(task.completedAt == past)
        #expect(feedback.toast?.message == "已完成")
    }

    @Test func reopeningChecklistGoalThenUndoKeepsOriginalDay() throws {
        let goal = try #require(try TaskStore.addGoal(named: "读完 4 本书", type: .checklist, targetInput: "", in: context))
        try TaskStore.completeGoal(goal, at: past, in: context)
        let feedback = CompletionFeedback()

        feedback.reopen(goal, in: context)
        #expect(goal.status == .open)

        feedback.undo()
        #expect(goal.completedAt == past)
        let id: UUID? = goal.id
        let generated = try context.fetch(FetchDescriptor<TaskItem>(predicate: #Predicate { $0.sourceGoalId == id }))
        #expect(generated.count == 1)
        #expect(generated.first?.completedAt == past)
    }

    @Test func goalEntriesStayCheckInsEvenAfterTheGoalIsDeleted() throws {
        let goal = try #require(try TaskStore.addGoal(named: "跑步", type: .counter, targetInput: "12", in: context))
        try TaskStore.checkIn(goal, amount: 1, at: past, in: context)
        let generated = try #require(try context.fetch(FetchDescriptor<TaskItem>()).first { $0.sourceGoalId == goal.id })
        #expect(generated.calendarCaption == "目标打卡 · 跑步")
        try TaskStore.deleteGoal(goal, in: context)
        #expect(generated.calendarCaption == "目标打卡")
        if case .orphanGoalTask = CalendarEntryKind(generated) {} else { Issue.record("expected an orphan goal task") }
    }
}
