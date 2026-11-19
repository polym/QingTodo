import Foundation
import Testing
@testable import QingCore

final class FakeCheckIn: CheckInRecord {
    var amount: Int
    var createdAt: Date
    var deletedAt: Date?

    init(_ amount: Int, at seconds: TimeInterval, deleted: Bool = false) {
        self.amount = amount
        self.createdAt = Date(timeIntervalSince1970: seconds)
        self.deletedAt = deleted ? Date(timeIntervalSince1970: seconds + 1) : nil
    }
}

struct CheckInRulesTests {
    @Test func totalSkipsDeletedCheckIns() {
        let items = [FakeCheckIn(5, at: 1), FakeCheckIn(3, at: 2, deleted: true), FakeCheckIn(8, at: 3)]
        #expect(CheckInRules.total(items) == 13)
        #expect(CheckInRules.total([FakeCheckIn]()) == 0)
    }

    @Test func logIsNewestFirstWithRunningProgress() {
        let items = [FakeCheckIn(8, at: 2), FakeCheckIn(20, at: 1), FakeCheckIn(9, at: 3, deleted: true), FakeCheckIn(5, at: 4)]
        let log = CheckInRules.log(items)
        #expect(log.map(\.amount) == [5, 8, 20])
        #expect(log.map(\.before) == [28, 20, 0])
        #expect(log.map(\.after) == [33, 28, 20])
        #expect(log.first?.record === items[3])
    }

    @Test func defaultAmountIsLastCheckInOrOne() {
        #expect(CheckInRules.defaultAmount([FakeCheckIn]()) == 1)
        let items = [FakeCheckIn(5, at: 1), FakeCheckIn(30, at: 2), FakeCheckIn(7, at: 3, deleted: true)]
        #expect(CheckInRules.defaultAmount(items) == 30)
    }

    @Test func amountMustBeAPositiveInteger() {
        #expect(CheckInRules.amount(from: " 5 ") == 5)
        #expect(CheckInRules.amount(from: "0") == nil)
        #expect(CheckInRules.amount(from: "x") == nil)
    }

    @Test func generatedTitleIsGoalNamePlusAmount() {
        #expect(CheckInRules.generatedTitle(goal: "跑步", amount: 5) == "跑步 +5")
    }

    @Test func checkInToastAndAnnouncement() {
        #expect(CheckInRules.toastMessage(goal: "读书", amount: 5) == "已打卡 读书 +5")
        #expect(CheckInRules.announcement(amount: 5, total: 50) == "已打卡 5，共 50")
    }

    @Test func checkInPreviewShowsWhatIsLeftOrThatTheGoalIsReached() {
        #expect(CheckInRules.preview(done: 45, amount: 5, target: 100) == "打卡后 45 → 50，还差 50")
        #expect(CheckInRules.preview(done: 96, amount: 5, target: 100) == "打卡后 96 → 101，达成目标")
        #expect(CheckInRules.preview(done: 100, amount: 5, target: 100) == "打卡后 100 → 105，达成目标")
    }

    @Test func checkInButtonTitleAndQuickAmounts() {
        #expect(CheckInRules.buttonTitle(amount: 5) == "打卡 +5")
        #expect(CheckInRules.quickAmounts == [1, 5, 10, 20])
    }

    @Test func onlyTheCheckInThatReachesTheTotalCrossesIt() {
        #expect(CheckInRules.crossesTarget(before: 96, amount: 5, target: 100))
        #expect(CheckInRules.crossesTarget(before: 95, amount: 5, target: 100))
        #expect(!CheckInRules.crossesTarget(before: 90, amount: 5, target: 100))
        // Already past the total: later check-ins do not celebrate again.
        #expect(!CheckInRules.crossesTarget(before: 100, amount: 5, target: 100))
        #expect(!CheckInRules.crossesTarget(before: 0, amount: 5, target: 0))
    }

    @Test func daysTakenCountsCalendarDaysIncludingBothEnds() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        let start = calendar.date(from: DateComponents(year: 2026, month: 11, day: 1, hour: 23))!
        #expect(CheckInRules.daysTaken(from: start, to: start, calendar: calendar) == 1)
        let nextMorning = calendar.date(from: DateComponents(year: 2026, month: 11, day: 2, hour: 7))!
        #expect(CheckInRules.daysTaken(from: start, to: nextMorning, calendar: calendar) == 2)
        let later = calendar.date(from: DateComponents(year: 2026, month: 11, day: 26, hour: 9))!
        #expect(CheckInRules.daysTaken(from: start, to: later, calendar: calendar) == 26)
    }

    @Test func celebrationSubtitle() {
        #expect(CheckInRules.celebrationSubtitle(progress: GoalProgress(done: 101, total: 100), days: 26) == "101 / 100，用了 26 天")
    }

    @Test func checkInTextsCarryTheUnit() {
        #expect(CheckInRules.generatedTitle(goal: "读书", amount: 5, unit: "本") == "读书 +5 本")
        #expect(CheckInRules.toastMessage(goal: "读书", amount: 5, unit: "本") == "已打卡 读书 +5 本")
        #expect(CheckInRules.announcement(amount: 5, total: 50, unit: "本") == "已打卡 5 本，共 50 本")
        #expect(CheckInRules.preview(done: 45, amount: 5, target: 100, unit: "本") == "打卡后 45 → 50 本，还差 50 本")
        #expect(CheckInRules.preview(done: 96, amount: 5, target: 100, unit: "公里") == "打卡后 96 → 101 公里，达成目标")
        #expect(CheckInRules.buttonTitle(amount: 5, unit: "本") == "打卡 +5 本")
        #expect(CheckInRules.celebrationSubtitle(progress: GoalProgress(done: 101, total: 100, unit: "公里"), days: 26) == "101 / 100 公里，用了 26 天")
    }

    @Test func counterProgressSumsCheckIns() {
        let p = CheckInRules.progress([FakeCheckIn(60, at: 1), FakeCheckIn(60, at: 2)], target: 100)
        #expect(p == GoalProgress(done: 120, total: 100))
        #expect(p.fraction == 1)
    }

    @Test func softDeleteAndRestore() {
        let c = FakeCheckIn(5, at: 1)
        c.softDelete(at: Date(timeIntervalSince1970: 9))
        #expect(CheckInRules.total([c]) == 0)
        c.restore()
        #expect(CheckInRules.total([c]) == 5)
    }
}
