import Foundation
import Testing
@testable import QingCore

struct GoalTileTests {
    var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        return c
    }

    /// Wednesday 2026-11-25 20:00 Shanghai.
    var now: Date { at(25, 20) }
    func at(_ d: Int, _ hour: Int = 9) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 11, day: d, hour: hour))!
    }

    func tile(_ done: Int, _ total: Int, _ checkIns: [(Date, Int)], firstWeekday: Int = 2) -> GoalTileStatus {
        GoalTileStatus(progress: GoalProgress(done: done, total: total, unit: "页"),
                 checkIns: checkIns, now: now, firstWeekday: firstWeekday, calendar: calendar)
    }

    @Test func openGoalShowsWhatIsLeftAndThisWeek() {
        // Week starts Monday 11-23: the 22nd does not count.
        let t = tile(45, 100, [(at(22), 10), (at(23), 5), (at(24), 7)])
        #expect(t.remaining == "还差 55 页")
        #expect(t.second == "本周 +12")
        #expect(!t.isCheckedToday && !t.isNear && !t.isReached)
    }

    @Test func weekFollowsTheFirstWeekdaySetting() {
        // Week starts Sunday 11-22.
        #expect(tile(45, 100, [(at(22), 10), (at(24), 7)], firstWeekday: 1).second == "本周 +17")
    }

    @Test func checkedInTodayReplacesTheWeekLine() {
        let t = tile(12, 30, [(at(25, 8), 2)])
        #expect(t.isCheckedToday)
        #expect(t.second == "今天已打卡")
    }

    @Test func nearMeansAtMostOneFifthLeft() {
        #expect(tile(80, 100, []).isNear)
        #expect(!tile(79, 100, []).isNear)
        #expect(!tile(100, 100, []).isNear)
    }

    @Test func reachedGoal() {
        let t = tile(100, 100, [])
        #expect(t.isReached)
        #expect(t.remaining == "做到了")
        #expect(t.second == "本周还没打卡")
    }
}
