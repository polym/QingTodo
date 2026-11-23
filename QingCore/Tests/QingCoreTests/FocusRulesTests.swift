import Foundation
import Testing
@testable import QingCore

struct FocusRulesTests {
    @Test func unknownOrMissingMeasureIsManual() {
        #expect(GoalMeasure(storedValue: nil) == .manual)
        #expect(GoalMeasure(storedValue: "bogus") == .manual)
        #expect(GoalMeasure(storedValue: "focus") == .focus)
    }

    @Test func checkInMinutesRoundsTheSessionToWholeMinutes() {
        #expect(FocusRules.checkInMinutes(durationSeconds: 1500) == 25)
        #expect(FocusRules.checkInMinutes(durationSeconds: 1529) == 25)
        #expect(FocusRules.checkInMinutes(durationSeconds: 1530) == 26)
        // A check-in is never zero.
        #expect(FocusRules.checkInMinutes(durationSeconds: 10) == 1)
    }

    @Test func onlyOpenFocusMeasuredCounterGoalsCanBeFocusedOn() {
        #expect(FocusRules.canFocus(isActiveOpen: true, type: .counter, measure: .focus))
        #expect(!FocusRules.canFocus(isActiveOpen: true, type: .counter, measure: .manual))
        #expect(!FocusRules.canFocus(isActiveOpen: true, type: .checklist, measure: .focus))
        #expect(!FocusRules.canFocus(isActiveOpen: false, type: .counter, measure: .focus))
    }

    @Test func remainingTextCountsTomatoesRoundedUp() {
        #expect(FocusRules.remainingText(minutesLeft: 450, focusMinutes: 25) == "还差约 18 个番茄")
        #expect(FocusRules.remainingText(minutesLeft: 451, focusMinutes: 25) == "还差约 19 个番茄")
        #expect(FocusRules.remainingText(minutesLeft: 0, focusMinutes: 25) == nil)
    }

    @Test func outcomeTellsWhereTheTomatoGoes() {
        #expect(FocusRules.outcomeText(target: "写周报", goalMinutes: nil) == "完成后记到「写周报」")
        #expect(FocusRules.outcomeText(target: "学英语", goalMinutes: 25) == "完成后「学英语」+25 分钟")
    }

    @Test func resultTellsWhereTheTomatoWent() {
        #expect(FocusRules.resultText(target: "写周报", goalMinutes: nil) == "完成一个番茄，已记到「写周报」")
        #expect(FocusRules.resultText(target: "学英语", goalMinutes: 25) == "完成一个番茄，「学英语」+25 分钟")
    }

    @Test func notCountedSaysTheGoalTookNothing() {
        #expect(FocusRules.notCountedText(target: "学英语") == "完成一个番茄，「学英语」已经不在进行中，没有计入")
    }

    @Test func targetSurvivesPersistence() throws {
        let target = FocusTarget(kind: .goal, id: UUID())
        let data = try JSONEncoder().encode(target)
        #expect(try JSONDecoder().decode(FocusTarget.self, from: data) == target)
    }
}
