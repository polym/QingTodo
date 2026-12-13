import Foundation
import Testing
@testable import QingCore

struct CompletionTimeTests {
    private static let cal: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        return c
    }()

    /// November 2026; the 15th is a Sunday.
    private func at(_ day: Int, _ hour: Int = 0, _ minute: Int = 0) -> Date {
        Self.cal.date(from: DateComponents(year: 2026, month: 11, day: day, hour: hour, minute: minute))!
    }

    private var now: Date { at(15, 14, 30) }

    private func completed(at date: Date?) -> FakeTask {
        let task = FakeTask(.completed)
        task.completedAt = date
        return task
    }

    @Test func onlyPlainCompletedTasksCanChangeTheirCompletionTime() {
        #expect(CompletionTime.canEdit(completed(at: at(15, 9))))
        #expect(!CompletionTime.canEdit(completed(at: nil)))
        #expect(!CompletionTime.canEdit(FakeTask(.open)))
        #expect(!CompletionTime.canEdit(FakeTask(.wontDo)))
        let trashed = completed(at: at(15, 9))
        trashed.deletedAt = at(15, 10)
        #expect(!CompletionTime.canEdit(trashed))
        let goal = completed(at: at(15, 9))
        goal.isGoal = true
        #expect(!CompletionTime.canEdit(goal))
        let generated = completed(at: at(15, 9))
        generated.isGenerated = true
        #expect(!CompletionTime.canEdit(generated))
    }

    @Test func theChipOfTheCompletionDayIsSelected() {
        #expect(CompletionTime.highlighted(for: at(15, 9, 12), now: now, calendar: Self.cal) == .today)
        #expect(CompletionTime.highlighted(for: at(14, 23, 59), now: now, calendar: Self.cal) == .yesterday)
        #expect(CompletionTime.highlighted(for: at(13), now: now, calendar: Self.cal) == .dayBeforeYesterday)
        #expect(CompletionTime.highlighted(for: at(12, 22), now: now, calendar: Self.cal) == nil)
        // Just past midnight, a minute ago is already yesterday.
        #expect(CompletionTime.highlighted(for: at(14, 23, 59), now: at(15, 0, 1), calendar: Self.cal) == .yesterday)
    }

    @Test func dayChipsNameAndFindTheirDay() {
        #expect(CompletionTime.DayChip.allCases.map(\.title) == ["今天", "昨天", "前天"])
        #expect(CompletionTime.DayChip.yesterday.day(relativeTo: now, calendar: Self.cal) == at(14))
        #expect(CompletionTime.DayChip.dayBeforeYesterday.day(relativeTo: now, calendar: Self.cal) == at(13))
    }

    @Test func movingTheDayKeepsTheTimeOfDayInWholeMinutes() {
        let original = at(15, 9, 12).addingTimeInterval(42)
        #expect(CompletionTime.moving(original, toDay: at(14), now: now, calendar: Self.cal) == at(14, 9, 12))
        #expect(CompletionTime.moving(original, toDay: at(2, 18), now: now, calendar: Self.cal) == at(2, 9, 12))
    }

    @Test func movingToTodayAtATimeStillToComeTakesNow() {
        let lateLastNight = at(14, 22, 0)
        let nowWithSeconds = now.addingTimeInterval(20)
        #expect(CompletionTime.moving(lateLastNight, toDay: at(15), now: nowWithSeconds, calendar: Self.cal) == at(15, 14, 30))
    }

    @Test func settingTheTimeKeepsTheDayAndRefusesTimesLaterThanNow() {
        let wheel = at(1, 8, 5).addingTimeInterval(30)
        #expect(CompletionTime.setting(time: wheel, on: at(14, 9, 12), now: now, calendar: Self.cal) == at(14, 8, 5))
        #expect(CompletionTime.setting(time: at(1, 14, 30), on: at(15, 9, 12), now: now, calendar: Self.cal) == at(15, 14, 30))
        #expect(CompletionTime.setting(time: at(1, 14, 31), on: at(15, 9, 12), now: now, calendar: Self.cal) == nil)
    }

    @Test func closingThePanelSaysWhereATaskWentWhenItLeftTheShownDay() {
        func hint(_ old: Date, _ new: Date, shownDay: Date?) -> String? {
            CompletionTime.leaveHint(from: old, to: new, shownDay: shownDay, now: now, calendar: Self.cal)
        }
        // Task Center shows today's completed tasks.
        #expect(hint(at(15, 9, 12), at(14, 22), shownDay: now) == "已改到 11月14日 周六完成")
        #expect(hint(at(15, 9, 12), at(15, 8), shownDay: now) == nil)
        // The Inbox's completed group is not split by day.
        #expect(hint(at(15, 9, 12), at(14, 22), shownDay: nil) == nil)
        // A Calendar day.
        #expect(hint(at(13, 10), at(15, 8), shownDay: at(13)) == "已改到今天完成")
        #expect(hint(at(13, 10), at(12, 10), shownDay: at(13)) == "已改到 11月12日 周四完成")
        #expect(hint(at(12, 10), at(13, 10), shownDay: at(13)) == nil)
    }
}
