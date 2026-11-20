import Foundation
import Testing
@testable import QingCore

final class FakeIdea: IdeaRecord {
    var text: String
    var createdAt: Date
    var status: IdeaStatus
    var deletedAt: Date?

    init(_ text: String = "", createdAt: Date, status: IdeaStatus = .pending, deletedAt: Date? = nil) {
        self.text = text
        self.createdAt = createdAt
        self.status = status
        self.deletedAt = deletedAt
    }
}

struct IdeaRulesTests {
    var calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        return c
    }()

    /// 2026-11-20 10:24 in Shanghai.
    var now: Date { calendar.date(from: DateComponents(year: 2026, month: 11, day: 20, hour: 10, minute: 24))! }

    private func at(_ month: Int, _ day: Int, _ hour: Int = 9, _ minute: Int = 0, year: Int = 2026) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
    }

    // MARK: Status

    @Test func unknownStoredStatusIsPending() {
        #expect(IdeaStatus(storedValue: "converted") == .converted)
        #expect(IdeaStatus(storedValue: "archived") == .pending)
        #expect(IdeaStatus(storedValue: "") == .pending)
    }

    @Test func onlyPendingAndKeptIdeasCanBeConverted() {
        #expect(IdeaRules.canConvert(.pending))
        #expect(IdeaRules.canConvert(.kept))
        #expect(!IdeaRules.canConvert(.converted))
    }

    @Test func actionsDependOnStatus() {
        #expect(IdeaRules.actions(for: .pending) == [.convert, .keep, .delete])
        #expect(IdeaRules.actions(for: .kept) == [.convert, .restore, .delete])
        #expect(IdeaRules.actions(for: .converted) == [.restore, .delete])
    }

    @Test func legalTransitions() {
        #expect(IdeaRules.status(after: .keep, from: .pending) == .kept)
        #expect(IdeaRules.status(after: .convert, from: .pending) == .converted)
        #expect(IdeaRules.status(after: .convert, from: .kept) == .converted)
        #expect(IdeaRules.status(after: .restore, from: .kept) == .pending)
        #expect(IdeaRules.status(after: .restore, from: .converted) == .pending)
    }

    @Test func illegalTransitionsReturnNil() {
        #expect(IdeaRules.status(after: .convert, from: .converted) == nil)
        #expect(IdeaRules.status(after: .keep, from: .kept) == nil)
        #expect(IdeaRules.status(after: .keep, from: .converted) == nil)
        #expect(IdeaRules.status(after: .restore, from: .pending) == nil)
        // Delete is a soft delete, not a status change.
        #expect(IdeaRules.status(after: .delete, from: .pending) == nil)
    }

    @Test func convertedIdeaRestoredToPendingCanBeConvertedAgain() {
        let idea = FakeIdea(createdAt: now, status: .converted)
        #expect(!idea.apply(.convert))
        #expect(idea.apply(.restore))
        #expect(idea.status == .pending)
        #expect(idea.apply(.convert))
        #expect(idea.status == .converted)
    }

    // MARK: Grouping

    @Test func pendingAndOrganizedAreNewestFirstAndSkipDeleted() {
        let old = FakeIdea("old", createdAt: at(11, 18))
        let new = FakeIdea("new", createdAt: at(11, 20))
        let kept = FakeIdea("kept", createdAt: at(11, 17), status: .kept)
        let converted = FakeIdea("converted", createdAt: at(11, 19), status: .converted)
        let gone = FakeIdea("gone", createdAt: at(11, 20, 10), deletedAt: now)
        let all = [old, kept, gone, new, converted]
        #expect(IdeaRules.pending(all).map(\.text) == ["new", "old"])
        #expect(IdeaRules.organized(all).map(\.text) == ["converted", "kept"])
        #expect(IdeaRules.pendingCount(all) == 2)
    }

    @Test func todayCountUsesCreationDayAndSkipsDeleted() {
        let all = [
            FakeIdea(createdAt: at(11, 20, 0, 5)),
            FakeIdea(createdAt: at(11, 20, 9), status: .kept),
            FakeIdea(createdAt: at(11, 19, 23, 59)),
            FakeIdea(createdAt: at(11, 20, 8), deletedAt: now),
        ]
        #expect(IdeaRules.todayCount(all, now: now, calendar: calendar) == 2)
    }

    // MARK: Text

    @Test func relativeTime() {
        #expect(IdeaRules.relativeTime(now.addingTimeInterval(-30), now: now, calendar: calendar) == "刚刚")
        #expect(IdeaRules.relativeTime(now.addingTimeInterval(-60), now: now, calendar: calendar) == "10:23")
        #expect(IdeaRules.relativeTime(at(11, 20, 8, 5), now: now, calendar: calendar) == "08:05")
        #expect(IdeaRules.relativeTime(at(11, 19, 23, 59), now: now, calendar: calendar) == "昨天")
        #expect(IdeaRules.relativeTime(at(11, 3), now: now, calendar: calendar) == "11月3日")
        #expect(IdeaRules.relativeTime(at(12, 30, year: 2025), now: now, calendar: calendar) == "2025年12月30日")
    }

    @Test func recordedAnnouncement() {
        #expect(IdeaRules.recordedAnnouncement("买猫砂") == "已记下：买猫砂")
    }

    // MARK: Overview and VoiceOver

    @Test func overviewText() {
        #expect(IdeaRules.overviewHeadline(pendingCount: 5) == "待整理 5 条")
        #expect(IdeaRules.overviewHeadline(pendingCount: 0) == "脑子里很清爽")
        #expect(IdeaRules.overviewCaption(todayCount: 3) == "今天记了 3 条")
        #expect(IdeaRules.overviewSpoken(todayCount: 3, pendingCount: 5) == "今天记了 3 条，待整理 5 条")
        #expect(IdeaRules.overviewSpoken(todayCount: 0, pendingCount: 0) == "今天记了 0 条，脑子里很清爽")
    }

    @Test func noteAccessibilityValueReadsTimeThenStatus() {
        let today = FakeIdea(createdAt: at(11, 20, 8, 5))
        let kept = FakeIdea(createdAt: at(11, 17), status: .kept)
        let converted = FakeIdea(createdAt: at(11, 18), status: .converted)
        let fresh = FakeIdea(createdAt: now)
        #expect(IdeaRules.accessibilityValue(today, now: now, calendar: calendar) == "今天 08:05")
        #expect(IdeaRules.accessibilityValue(fresh, now: now, calendar: calendar) == "刚刚")
        #expect(IdeaRules.accessibilityValue(kept, now: now, calendar: calendar) == "11月17日，已留存")
        #expect(IdeaRules.accessibilityValue(converted, now: now, calendar: calendar) == "11月18日，已转任务")
    }

    // MARK: Focus after a note leaves the wall

    @Test func focusMovesToNextThenPreviousThenNothing() {
        #expect(IdeaRules.neighbor(of: "b", in: ["a", "b", "c"]) == "c")
        #expect(IdeaRules.neighbor(of: "c", in: ["a", "b", "c"]) == "b")
        #expect(IdeaRules.neighbor(of: "a", in: ["a"]) == nil)
        #expect(IdeaRules.neighbor(of: "x", in: ["a"]) == nil)
    }
}
