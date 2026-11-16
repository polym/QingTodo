import Foundation
import Testing
@testable import QingCore

struct ComposerRulesTests {
    var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        return c
    }

    func at(_ d: Int, _ hour: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 11, day: d, hour: hour))!
    }

    /// Wednesday 2026-11-18.
    var wednesday: Date { at(18, 10) }
    /// Sunday 2026-11-15: next Monday is tomorrow.
    var sunday: Date { at(15, 20) }

    func chip(_ due: Date?, now: Date) -> QuickDate? {
        QuickDate.highlighted(for: due, now: now, calendar: calendar)
    }

    @Test func highlightsThePresetMatchingTheDate() {
        #expect(chip(at(18), now: wednesday) == .today)
        #expect(chip(at(19, 15), now: wednesday) == .tomorrow)
        #expect(chip(at(23), now: wednesday) == .nextMonday)
        #expect(chip(at(25), now: wednesday) == nil)
        #expect(chip(nil, now: wednesday) == QuickDate.none)
    }

    @Test func tomorrowWinsWhenNextMondayIsTomorrow() {
        #expect(chip(at(16), now: sunday) == .tomorrow)
    }

    @Test func tappingTheHighlightedChipClearsTheDate() {
        let today = at(18)
        #expect(QuickDate.today.toggled(current: today, now: wednesday, calendar: calendar) == nil)
        #expect(QuickDate.tomorrow.toggled(current: today, now: wednesday, calendar: calendar) == at(19))
        #expect(QuickDate.nextMonday.toggled(current: at(16), now: sunday, calendar: calendar) == nil)
    }

    @Test func addedAnnouncementNamesTheDay() {
        #expect(ComposerRules.addedAnnouncement(title: "买牛奶", due: at(18), now: wednesday, calendar: calendar) == "已添加：买牛奶，今天")
        #expect(ComposerRules.addedAnnouncement(title: "买牛奶", due: at(19), now: wednesday, calendar: calendar) == "已添加：买牛奶，明天")
        #expect(ComposerRules.addedAnnouncement(title: "买牛奶", due: at(25), now: wednesday, calendar: calendar) == "已添加：买牛奶，11月25日 周三")
        #expect(ComposerRules.addedAnnouncement(title: "买牛奶", due: nil, now: wednesday, calendar: calendar) == "已添加：买牛奶")
    }

    @Test func defaultDateDependsOnThePage() {
        #expect(ComposerRules.defaultDue(on: .taskCenter, now: wednesday, calendar: calendar) == at(18))
        #expect(ComposerRules.defaultDue(on: .inbox, now: wednesday, calendar: calendar) == nil)
    }
}
