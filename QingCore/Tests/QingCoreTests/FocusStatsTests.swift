import Foundation
import Testing
@testable import QingCore

struct FocusStatsTests {
    var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        return c
    }

    func at(_ day: Int, hour: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 10, day: day, hour: hour))!
    }

    var now: Date { at(17, hour: 15) }
    let taskA = UUID()
    let taskB = UUID()

    func entry(_ day: Int, hour: Int = 12, minutes: Int = 25, task: UUID? = nil) -> FocusEntry {
        FocusEntry(taskId: task, endedAt: at(day, hour: hour), durationSeconds: minutes * 60)
    }

    @Test func todaySummaryCountsOnlyToday() {
        let entries = [entry(17, hour: 9), entry(17, hour: 14), entry(16, hour: 23)]
        let today = FocusStats.today(entries, now: now, calendar: calendar)
        #expect(today.count == 2)
        #expect(today.totalSeconds == 50 * 60)
    }

    @Test func lastSevenDaysIsOldestFirstWithEmptyDays() {
        let entries = [entry(17), entry(17), entry(15, minutes: 10), entry(10)]
        let days = FocusStats.lastDays(7, entries, now: now, calendar: calendar)
        #expect(days.count == 7)
        #expect(days.first?.day == at(11, hour: 0))
        #expect(days.last?.day == at(17, hour: 0))
        #expect(days.map(\.totalSeconds) == [0, 0, 0, 0, 600, 0, 3000])
    }

    @Test func perTaskTotalsAreLargestFirstAndSkipUnlinked() {
        let entries = [
            entry(17, task: taskA),
            entry(16, minutes: 60, task: taskB),
            entry(15, task: taskA),
            entry(15),
        ]
        let totals = FocusStats.byTask(entries)
        #expect(totals.map(\.taskId) == [taskB, taskA])
        #expect(totals.map(\.totalSeconds) == [3600, 3000])
        #expect(totals.first?.count == 1)
        #expect(totals.last?.count == 2)
    }

    @Test func perTaskTiesBreakByCount() {
        let entries = [entry(17, minutes: 30, task: taskA), entry(17, minutes: 15, task: taskB), entry(16, minutes: 15, task: taskB)]
        let totals = FocusStats.byTask(entries)
        #expect(totals.map(\.taskId) == [taskB, taskA])
    }

    @Test func emptyInputGivesZeros() {
        #expect(FocusStats.today([], now: now, calendar: calendar).count == 0)
        #expect(FocusStats.lastDays(7, [], now: now, calendar: calendar).allSatisfy { $0.totalSeconds == 0 })
        #expect(FocusStats.byTask([]).isEmpty)
    }

    @Test func formatsDurations() {
        #expect(FocusStats.format(seconds: 0) == "0 分钟")
        #expect(FocusStats.format(seconds: 25 * 60) == "25 分钟")
        #expect(FocusStats.format(seconds: 90 * 60) == "1 小时 30 分钟")
        #expect(FocusStats.format(seconds: 120 * 60) == "2 小时")
    }
}
