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
    private static let cal: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        return c
    }()

    private func at(_ day: Int, _ hour: Int = 0, _ minute: Int = 0) -> Date {
        Self.cal.date(from: DateComponents(year: 2026, month: 11, day: day, hour: hour, minute: minute))!
    }

    @Test func checkInTimeRangeRunsFromGoalCreationDayToNow() {
        let range = CheckInRules.timeRange(goalCreatedAt: at(20, 15, 30), completedAt: nil, now: at(27, 21, 10), calendar: Self.cal)
        #expect(range.lowerBound == at(20))
        #expect(range.upperBound == at(27, 21, 10))
    }

    @Test func onlyLiveCheckInsOfHandCountedGoalsCanMove() {
        #expect(CheckInRules.canMoveTime(FakeCheckIn(5, at: 1), measure: .manual))
        #expect(!CheckInRules.canMoveTime(FakeCheckIn(5, at: 1, deleted: true), measure: .manual))
        #expect(!CheckInRules.canMoveTime(FakeCheckIn(25, at: 1), measure: .focus))
    }

    @Test func goalMadeJustBeforeMidnightStillAllowsItsWholeFirstDay() {
        let range = CheckInRules.timeRange(goalCreatedAt: at(26, 23, 59), completedAt: nil, now: at(27, 0, 5), calendar: Self.cal)
        #expect(range.contains(at(26, 8)))
        #expect(!range.contains(at(25, 23, 59)))
        #expect(range.contains(at(27, 0, 5)))
        #expect(!range.contains(at(27, 0, 6)))
    }

    @Test func finishedGoalCapsCheckInTimeAtCompletion() {
        let range = CheckInRules.timeRange(goalCreatedAt: at(20, 9), completedAt: at(24, 18), now: at(27, 21, 10), calendar: Self.cal)
        #expect(range.upperBound == at(24, 18))
    }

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

struct CheckInPaceTests {
    var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        return c
    }

    /// Sunday 2026-11-15 15:00 Shanghai.
    var now: Date { at(15, 15) }

    func at(_ day: Int, _ hour: Int, month: Int = 11, year: Int = 2026) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
    }

    func checkIn(_ amount: Int, _ date: Date, deleted: Bool = false) -> FakeCheckIn {
        let c = FakeCheckIn(amount, at: date.timeIntervalSince1970)
        if deleted { c.deletedAt = date }
        return c
    }

    @Test func dailyTotalsCoverTheLastSevenDaysOldestFirst() {
        let items = [
            checkIn(9, at(8, 20)),          // a day before the window
            checkIn(4, at(9, 10)),
            checkIn(1, at(14, 0)),          // just after midnight
            checkIn(2, at(14, 23)),
            checkIn(7, at(14, 12), deleted: true),
            checkIn(3, at(15, 8)),
        ]
        let days = CheckInRules.dailyTotals(items, now: now, calendar: calendar)
        #expect(days.map(\.day) == (9...15).map { calendar.startOfDay(for: at($0, 12)) })
        #expect(days.map(\.total) == [4, 0, 0, 0, 0, 3, 3])
    }

    @Test func logGroupsByDayNewestFirstWithDayTotals() {
        let items = [checkIn(2, at(14, 23)), checkIn(3, at(15, 8)), checkIn(1, at(14, 0)), checkIn(5, at(15, 9))]
        let groups = CheckInRules.logByDay(items, calendar: calendar)
        #expect(groups.map(\.day) == [calendar.startOfDay(for: at(15, 12)), calendar.startOfDay(for: at(14, 12))])
        #expect(groups.map(\.total) == [8, 3])
        #expect(groups[0].entries.map(\.amount) == [5, 3])
        #expect(groups[1].entries.map(\.after) == [3, 1])
    }

    @Test func paceAveragesFromTheFirstCheckInAndProjectsAfterThreeActiveDays() {
        let items = [checkIn(6, at(6, 9)), checkIn(5, at(10, 9)), checkIn(5, at(15, 7))]
        let pace = CheckInRules.pace(items, target: 100, isOpen: true, now: now, calendar: calendar)
        // 16 over Nov 6...15 (10 days).
        #expect(pace?.dailyAverage == 1.6)
        #expect(pace?.averageText(unit: "本") == "日均 1.6 本")
        // 84 left at 1.6 a day: 53 more days.
        #expect(pace?.projectedDate == calendar.startOfDay(for: at(7, 12, month: 1, year: 2027)))
    }

    @Test func paceSkipsTheProjectionWhenItWouldMislead() {
        let twoDays = [checkIn(6, at(6, 9)), checkIn(5, at(15, 7))]
        #expect(CheckInRules.pace(twoDays, target: 100, isOpen: true, now: now, calendar: calendar)?.projectedDate == nil)
        let threeDays = [checkIn(60, at(6, 9)), checkIn(30, at(10, 9)), checkIn(20, at(15, 7))]
        // Reached, or finished: only the average.
        #expect(CheckInRules.pace(threeDays, target: 100, isOpen: true, now: now, calendar: calendar)?.projectedDate == nil)
        #expect(CheckInRules.pace(threeDays, target: 500, isOpen: false, now: now, calendar: calendar)?.projectedDate == nil)
        #expect(CheckInRules.pace([FakeCheckIn](), target: 100, isOpen: true, now: now, calendar: calendar) == nil)
        #expect(CheckInRules.pace([checkIn(3, at(15, 7))], target: 100, isOpen: true, now: now, calendar: calendar)?.averageText(unit: nil) == "日均 3.0")
    }
}
