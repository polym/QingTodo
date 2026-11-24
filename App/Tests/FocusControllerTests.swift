import Foundation
import QingCore
import SwiftData
import Testing
@testable import QingTodo

@MainActor
struct FocusControllerTests {
    let container: ModelContainer
    let focus: FocusController
    let t0 = Date(timeIntervalSince1970: 1_800_000_000)
    var context: ModelContext { container.mainContext }

    init() throws {
        container = try TaskStore.makeContainer(inMemory: true)
        focus = FocusController(defaults: UserDefaults(suiteName: UUID().uuidString)!, showsLiveActivity: false)
        focus.container = container
    }

    private func finishOneFocus() {
        focus.start(at: t0)
        focus.tick(at: t0.addingTimeInterval(25 * 60))
    }

    @Test func finishedFocusOnTaskIsRecordedAndCounted() throws {
        let inbox = try TaskStore.ensureInbox(in: context)
        let task = try #require(TaskStore.addTask(titled: "写周报", to: inbox, in: context))
        focus.open(FocusTarget(kind: .task, id: task.id))
        finishOneFocus()

        let sessions = try context.fetch(FetchDescriptor<FocusSession>())
        #expect(sessions.map(\.taskId) == [task.id])
        #expect(focus.totals[task.id]?.count == 1)
        #expect(focus.result == "完成一个番茄，已记到「写周报」")
        #expect(focus.timer.phase == .shortBreak)
    }

    @Test func finishedFocusOnFocusGoalChecksInItsMinutes() throws {
        let goal = try #require(try TaskStore.addGoal(named: "学英语", type: .counter, targetInput: "600", measure: .focus, in: context))
        #expect(goal.goalUnit == "分钟")
        focus.open(FocusTarget(kind: .goal, id: goal.id))
        finishOneFocus()

        #expect(goal.goalProgress.done == 25)
        let generated = try context.fetch(FetchDescriptor<TaskItem>()).filter { $0.sourceGoalId == goal.id }
        #expect(generated.map(\.title) == ["学英语 +25 分钟"])
        #expect(focus.result == "完成一个番茄，「学英语」+25 分钟")
    }

    @Test func goalFinishedDuringTheFocusIsNotCheckedIn() throws {
        let goal = try #require(try TaskStore.addGoal(named: "学英语", type: .counter, targetInput: "600", measure: .focus, in: context))
        focus.open(FocusTarget(kind: .goal, id: goal.id))
        focus.start(at: t0)
        try TaskStore.completeGoal(goal, in: context)
        focus.tick(at: t0.addingTimeInterval(25 * 60))
        #expect(goal.goalProgress.done == 0)
        #expect(focus.result == "完成一个番茄，「学英语」已经不在进行中，没有计入")
    }

    @Test func switchingTargetKeepsTheLongBreakCount() throws {
        let inbox = try TaskStore.ensureInbox(in: context)
        let a = try #require(TaskStore.addTask(titled: "a", to: inbox, in: context))
        let b = try #require(TaskStore.addTask(titled: "b", to: inbox, in: context))
        focus.open(FocusTarget(kind: .task, id: a.id))
        finishOneFocus()
        focus.open(FocusTarget(kind: .task, id: b.id))
        #expect(focus.timer.phase == .focus)
        #expect(focus.timer.completedFocusCount == 1)
    }

    @Test func manualGoalIsNotCheckedInByFocus() throws {
        let goal = try #require(try TaskStore.addGoal(named: "读书", type: .counter, targetInput: "12", unitInput: "本", in: context))
        #expect(!goal.canFocusAsGoal)
        focus.open(FocusTarget(kind: .goal, id: goal.id))
        finishOneFocus()
        #expect(goal.goalProgress.done == 0)
    }

    @Test func abandonedFocusRecordsNothing() throws {
        let inbox = try TaskStore.ensureInbox(in: context)
        let task = try #require(TaskStore.addTask(titled: "a", to: inbox, in: context))
        focus.open(FocusTarget(kind: .task, id: task.id))
        focus.start(at: t0)
        focus.abandon()
        focus.tick(at: t0.addingTimeInterval(25 * 60))
        #expect(try context.fetchCount(FetchDescriptor<FocusSession>()) == 0)
    }

    @Test func openingAnotherTargetWhileRunningKeepsTheCurrentOne() throws {
        let inbox = try TaskStore.ensureInbox(in: context)
        let a = try #require(TaskStore.addTask(titled: "a", to: inbox, in: context))
        let b = try #require(TaskStore.addTask(titled: "b", to: inbox, in: context))
        focus.open(FocusTarget(kind: .task, id: a.id))
        focus.start(at: t0)
        focus.isPresented = false
        focus.open(FocusTarget(kind: .task, id: b.id))
        #expect(focus.target?.id == a.id)
        #expect(focus.isPresented)
        #expect(focus.isFocusing(on: a.id))
    }

    @Test func closingAnIdleSessionLetsTheTargetGo() throws {
        let inbox = try TaskStore.ensureInbox(in: context)
        let task = try #require(TaskStore.addTask(titled: "a", to: inbox, in: context))
        focus.open(FocusTarget(kind: .task, id: task.id))
        focus.close()
        #expect(focus.target == nil)
        #expect(!focus.isPresented)
    }

    @Test func runningTimerSurvivesRelaunch() throws {
        let defaults = UserDefaults(suiteName: UUID().uuidString)!
        let first = FocusController(defaults: defaults, showsLiveActivity: false)
        let id = UUID()
        first.open(FocusTarget(kind: .task, id: id))
        first.start(at: t0)
        let relaunched = FocusController(defaults: defaults, showsLiveActivity: false)
        #expect(relaunched.target?.id == id)
        #expect(relaunched.timer.state == .running)
    }
}
