import Foundation
import Testing
@testable import QingCore

struct AllDoneCelebrationTests {
    var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        return c
    }
    func at(_ d: Int, _ hour: Int) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 11, day: d, hour: hour))!
    }

    func shows(_ before: Int, _ after: Int, lastShown: Date?, now: Date) -> Bool {
        AllDoneCelebration.shouldShow(remainingBefore: before, remainingAfter: after, lastShown: lastShown, now: now, calendar: calendar)
    }

    @Test func showsWhenTheLastTaskOfTodayIsDone() {
        #expect(shows(1, 0, lastShown: nil, now: at(25, 18)))
        #expect(!shows(2, 1, lastShown: nil, now: at(25, 18)))
        // Nothing was left to begin with: no celebration.
        #expect(!shows(0, 0, lastShown: nil, now: at(25, 18)))
    }

    @Test func onlyOncePerDay() {
        // Undo, then complete again the same day.
        #expect(!shows(1, 0, lastShown: at(25, 18), now: at(25, 19)))
        #expect(shows(1, 0, lastShown: at(24, 22), now: at(25, 8)))
    }
}
