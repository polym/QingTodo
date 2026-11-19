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
        #expect(p == GoalProgress(done: 3, total: 5, unit: "项"))
    }

    @Test func onlyChecklistGoalsGenerateATaskWhenFinished() {
        #expect(GoalRules.generatesTaskOnCompletion(.checklist))
        #expect(!GoalRules.generatesTaskOnCompletion(.counter))
    }

    @Test func completionIsSuggestedForOpenGoalsThatReachedTheirTotal() {
        let open = goal()
        #expect(GoalRules.suggestsCompletion(open, progress: GoalProgress(done: 3, total: 3)))
        #expect(GoalRules.suggestsCompletion(open, progress: GoalProgress(done: 120, total: 100)))
        #expect(!GoalRules.suggestsCompletion(open, progress: GoalProgress(done: 2, total: 3)))
        #expect(!GoalRules.suggestsCompletion(open, progress: GoalProgress(done: 0, total: 0)))
        #expect(!GoalRules.suggestsCompletion(goal(.completed, completedAt: .now), progress: GoalProgress(done: 3, total: 3)))
    }

    @Test func unitsFollowNumbersWithASpaceAndAreOptional() {
        let p = GoalProgress(done: 45, total: 100, unit: "本")
        #expect(p.amountText == "45 / 100 本")
        #expect(p.statusText == "还差 55 本")
        #expect(p.accessibilityText == "已完成 45 本，目标 100 本")
        #expect(GoalProgress(done: 101, total: 100, unit: "公里").statusText == "超出 1 公里")
        #expect(GoalProgress(done: 100, total: 100, unit: "公里").statusText == "已达成")
        #expect(GoalProgress(done: 45, total: 100).amountText == "45 / 100")
    }

    @Test func unitInputIsTrimmedOptionalAndAtMostFourCharacters() {
        #expect(GoalRules.unit(from: " 本 ") == "本")
        #expect(GoalRules.unit(from: "   ") == nil)
        #expect(GoalRules.unit(from: "") == nil)
        #expect(GoalRules.unit(from: "公里每天跑") == "公里每天")
    }

    @Test func progressStatusSaysWhatIsLeftReachedOrOver() {
        #expect(GoalProgress(done: 45, total: 100).statusText == "还差 55")
        #expect(GoalProgress(done: 100, total: 100).statusText == "已达成")
        #expect(GoalProgress(done: 101, total: 100).statusText == "超出 1")
        #expect(GoalProgress(done: 101, total: 100).isReached)
        #expect(!GoalProgress(done: 0, total: 0).isReached)
    }
}
