import Foundation
import Testing
@testable import QingCore

struct TriageSessionTests {
    let now = Date(timeIntervalSince1970: 1_000_000)

    @Test func queueIsAPendingSnapshotOldestFirst() {
        let new = FakeIdea("new", createdAt: now)
        let old = FakeIdea("old", createdAt: now.addingTimeInterval(-100))
        let kept = FakeIdea("kept", createdAt: now.addingTimeInterval(-200), status: .kept)
        let gone = FakeIdea("gone", createdAt: now.addingTimeInterval(-300), deletedAt: now)
        #expect(IdeaRules.triageQueue([new, kept, old, gone]).map(\.text) == ["old", "new"])
    }

    @Test func recordsOnlyTheCurrentCardAndCountsProgress() {
        var session = TriageSession(queue: ["a", "b", "c"])
        #expect(session.current == "a")
        #expect(session.progressText == "1 / 3")
        let stale = session.record(.keep, for: "b")
        #expect(!stale, "A stale tap on another card is ignored")
        let recorded = session.record(.keep, for: "a")
        #expect(recorded)
        #expect(session.current == "b")
        #expect(session.cardValue == "第 2 条，共 3 条")
        #expect(session.canUndo)
    }

    @Test func undoGoesBackOneStepAtATimeToTheFirstCard() {
        var session = TriageSession(queue: ["a", "b"])
        session.record(.convert, for: "a")
        session.record(.delete, for: "b")
        #expect(session.isFinished)
        #expect(session.current == nil)
        let last = session.undoLast()
        #expect(last?.id == "b")
        #expect(session.current == "b")
        let first = session.undoLast()
        #expect(first?.outcome == .convert)
        #expect(session.current == "a")
        let none = session.undoLast()
        #expect(none == nil)
        #expect(!session.canUndo)
    }

    @Test func summaryCountsEachOutcome() {
        var session = TriageSession(queue: ["a", "b", "c", "d", "e"])
        session.record(.convert, for: "a")
        session.record(.keep, for: "b")
        session.record(.convert, for: "c")
        session.record(.delete, for: "d")
        session.record(.keep, for: "e")
        #expect(session.summary == "转入 2 条 · 留着 2 条 · 删除 1 条")
    }

    @Test func outcomeAnnouncements() {
        #expect(TriageSession<String>.Outcome.keep.message == "已留着")
        #expect(TriageSession<String>.Outcome.convert.message == "已转入收集箱")
        #expect(TriageSession<String>.Outcome.delete.message == "已删除")
    }
}
