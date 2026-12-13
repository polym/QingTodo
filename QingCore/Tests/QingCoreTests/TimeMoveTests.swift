import Foundation
import Testing
@testable import QingCore

struct TimeMoveTests {
    private static let cal: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        return c
    }()

    private func at(_ day: Int, _ hour: Int = 0, _ minute: Int = 0) -> Date {
        Self.cal.date(from: DateComponents(year: 2026, month: 11, day: day, hour: hour, minute: minute))!
    }

    @Test func rangeRunsToNowFromAnyPastDay() {
        let range = TimeMove.range(notAfter: nil, now: at(27, 21, 10))
        #expect(range.lowerBound == .distantPast)
        #expect(range.upperBound == at(27, 21, 10))
    }

    @Test func anyPastDayCanBeBackfilled() {
        let range = TimeMove.range(notAfter: nil, now: at(27, 0, 5))
        #expect(range.contains(at(26, 8)))
        #expect(range.contains(at(1)))
        #expect(!range.contains(at(27, 0, 6)))
    }

    @Test func anEarlierCapEndsTheRange() {
        let range = TimeMove.range(notAfter: at(24, 18), now: at(27, 21, 10))
        #expect(range.upperBound == at(24, 18))
    }

    @Test func moveDateTakesTheDayFromOnePickerAndTheTimeFromTheOther() {
        // Yesterday 21:10 moved to today 08:00: the wheel's own date does not matter.
        let moved = TimeMove.moveDate(day: at(27), time: at(3, 8, 0), calendar: Self.cal)
        #expect(moved == at(27, 8, 0))
        // Seconds are dropped, so a minute that looks valid stays valid.
        let withSeconds = at(26, 22, 0).addingTimeInterval(42)
        #expect(TimeMove.moveDate(day: at(25, 13), time: withSeconds, calendar: Self.cal) == at(25, 22, 0))
    }

    @Test func moveDateSkipsTimesASpringForwardDayDoesNotHave() {
        var newYork = Calendar(identifier: .gregorian)
        newYork.timeZone = TimeZone(identifier: "America/New_York")!
        // 2026-03-08 jumps from 02:00 to 03:00.
        let day = newYork.date(from: DateComponents(year: 2026, month: 3, day: 8))!
        let wheel = newYork.date(from: DateComponents(year: 2026, month: 3, day: 1, hour: 2, minute: 30))!
        let moved = TimeMove.moveDate(day: day, time: wheel, calendar: newYork)
        let parts = newYork.dateComponents([.day, .hour], from: moved)
        #expect(parts.day == 8)
        #expect(parts.hour == 3)
    }

    @Test func nearDaysAreWordsAndOlderDaysAreNot() {
        let now = at(27, 9)
        #expect(TimeMove.dayWord(at(27, 23, 59), now: now, calendar: Self.cal) == "今天")
        #expect(TimeMove.dayWord(at(26, 23, 59), now: now, calendar: Self.cal) == "昨天")
        #expect(TimeMove.dayWord(at(26), now: now, calendar: Self.cal) == "昨天")
        #expect(TimeMove.dayWord(at(25, 12), now: now, calendar: Self.cal) == "前天")
        #expect(TimeMove.dayWord(at(24, 23, 59), now: now, calendar: Self.cal) == nil)
        // Just past midnight, a minute ago is already yesterday.
        #expect(TimeMove.dayWord(at(26, 23, 59), now: at(27, 0, 1), calendar: Self.cal) == "昨天")
    }

    @Test func aTimeLaterThanNowSaysSoAndKeepsThePickedValue() {
        let now = at(27, 14, 32)
        #expect(TimeMove.problem(at(27, 14, 32), now: now, calendar: Self.cal) == nil)
        #expect(TimeMove.problem(at(27, 9, 10), now: now, calendar: Self.cal) == nil)
        #expect(TimeMove.problem(at(27, 14, 33), now: now, calendar: Self.cal) == "晚于现在（14:32），请选更早的时间")
        // Today 23:59 is still "later than now" right after midnight.
        #expect(TimeMove.problem(at(27, 23, 59), now: at(27, 0, 1), calendar: Self.cal) == "晚于现在（00:01），请选更早的时间")
        #expect(TimeMove.problem(at(26, 23, 59), now: at(27, 0, 1), calendar: Self.cal) == nil)
    }

    @Test func theSaveButtonNamesNearDaysByWordAndOlderDaysWithoutTheWeekday() {
        let now = at(27, 14, 32)
        #expect(TimeMove.buttonTitle(at(27, 9, 10), now: now, calendar: Self.cal) == "改到 今天 09:10")
        #expect(TimeMove.buttonTitle(at(26, 21, 10), now: now, calendar: Self.cal) == "改到 昨天 21:10")
        #expect(TimeMove.buttonTitle(at(25, 22, 0), now: now, calendar: Self.cal) == "改到 前天 22:00")
        #expect(TimeMove.buttonTitle(at(24, 22, 0), now: now, calendar: Self.cal) == "改到 11月24日 22:00")
    }

    @Test func aCapEarlierThanNowNamesTheCompletionTime() {
        let now = at(27, 21, 10)
        let completed = at(24, 18, 5)
        #expect(TimeMove.problem(at(24, 18, 5), notAfter: completed, now: now, calendar: Self.cal) == nil)
        #expect(TimeMove.problem(at(24, 18, 6), notAfter: completed, now: now, calendar: Self.cal) == "晚于完成时间（11月24日 18:05），请选更早的时间")
    }
}
