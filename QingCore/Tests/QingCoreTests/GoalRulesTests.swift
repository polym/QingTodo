import Foundation
import Testing
@testable import QingCore

struct GoalRulesTests {
    func goal(_ status: TaskStatus = .open, sortOrder: Int = 0, completedAt: Date? = nil) -> FakeTask {
        let g = FakeTask(status, sortOrder: sortOrder)
        g.isGoal = true
        g.completedAt = completedAt
        return g
    }

    @Test func nameIsTrimmedAndBlankIsInvalid() {
        #expect(GoalRules.name(from: "  跑步 ") == "跑步")
        #expect(GoalRules.name(from: "   ") == nil)
    }

    @Test func targetMustBeAPositiveInteger() {
        #expect(GoalRules.target(from: " 100 ") == 100)
        #expect(GoalRules.target(from: "0") == nil)
        #expect(GoalRules.target(from: "-3") == nil)
        #expect(GoalRules.target(from: "1.5") == nil)
        #expect(GoalRules.target(from: "abc") == nil)
        #expect(GoalRules.target(from: "") == nil)
    }

    @Test func counterNeedsATargetButChecklistDoesNot() {
        #expect(GoalRules.canCreate(name: "跑步", type: .counter, targetInput: "100"))
        #expect(!GoalRules.canCreate(name: "跑步", type: .counter, targetInput: ""))
        #expect(GoalRules.canCreate(name: "装修", type: .checklist, targetInput: ""))
        #expect(!GoalRules.canCreate(name: " ", type: .checklist, targetInput: ""))
    }

    @Test func activeGoalsAreOpenNotDeletedInManualOrder() {
        let b = goal(sortOrder: 1)
        let a = goal(sortOrder: 0)
        let done = goal(.completed, completedAt: .now)
        let deleted = goal()
        deleted.deletedAt = .now
        let plain = FakeTask()
        let result = GoalRules.active([b, a, done, deleted, plain])
        #expect(result.map(ObjectIdentifier.init) == [a, b].map(ObjectIdentifier.init))
    }

    @Test func completedGoalsAreNewestFirst() {
        let old = goal(.completed, completedAt: Date(timeIntervalSince1970: 100))
        let new = goal(.completed, completedAt: Date(timeIntervalSince1970: 200))
        let result = GoalRules.completed([old, new, goal()])
        #expect(result.map(ObjectIdentifier.init) == [new, old].map(ObjectIdentifier.init))
    }

    @Test func progressFractionIsCappedAtFull() {
        #expect(GoalProgress(done: 45, total: 100).fraction == 0.45)
        #expect(GoalProgress(done: 1080, total: 1000).fraction == 1)
        #expect(GoalProgress(done: 0, total: 0).fraction == 0)
        #expect(GoalProgress(done: 1080, total: 1000).text == "1080/1000")
    }

    @Test func progressAccessibilityText() {
        #expect(GoalProgress(done: 45, total: 100).accessibilityText == "已完成 45，目标 100")
    }

    @Test func checklistProgressComesFromSubtasks() {
        let p = GoalProgress(SubtaskProgress(done: 3, total: 5))
        #expect(p == GoalProgress(done: 3, total: 5))
    }

    @Test func onlyChecklistGoalsGenerateATaskWhenFinished() {
        #expect(GoalRules.generatesTaskOnCompletion(.checklist))
        #expect(!GoalRules.generatesTaskOnCompletion(.counter))
    }

    @Test func completionIsSuggestedOnlyForOpenFullyCheckedChecklists() {
        let open = goal()
        let full = SubtaskProgress(done: 3, total: 3)
        #expect(GoalRules.suggestsCompletion(open, type: .checklist, progress: full))
        #expect(!GoalRules.suggestsCompletion(open, type: .checklist, progress: SubtaskProgress(done: 2, total: 3)))
        #expect(!GoalRules.suggestsCompletion(open, type: .checklist, progress: SubtaskProgress(done: 0, total: 0)))
        #expect(!GoalRules.suggestsCompletion(open, type: .counter, progress: full))
        #expect(!GoalRules.suggestsCompletion(goal(.completed, completedAt: .now), type: .checklist, progress: full))
    }
}
