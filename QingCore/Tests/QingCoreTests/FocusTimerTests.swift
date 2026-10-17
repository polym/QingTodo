import Foundation
import Testing
@testable import QingCore

struct FocusTimerTests {
    let t0 = Date(timeIntervalSince1970: 1_000_000)
    let config = FocusConfig(focusMinutes: 25, shortBreakMinutes: 5, longBreakMinutes: 15, longBreakEvery: 4)

    func minutes(_ m: Double) -> TimeInterval { m * 60 }

    @Test func startsIdleOnFocusWithFullDuration() {
        let timer = FocusTimer()
        #expect(timer.phase == .focus)
        #expect(timer.state == .idle)
        #expect(timer.remaining(at: t0, config: config) == minutes(25))
    }

    @Test func remainingCountsDownFromEndTimestamp() {
        var timer = FocusTimer()
        timer.start(at: t0, config: config)
        #expect(timer.remaining(at: t0.addingTimeInterval(minutes(10)), config: config) == minutes(15))
    }

    @Test func remainingNeverGoesNegative() {
        var timer = FocusTimer()
        timer.start(at: t0, config: config)
        #expect(timer.remaining(at: t0.addingTimeInterval(minutes(60)), config: config) == 0)
    }

    @Test func pauseFreezesAndResumeContinues() {
        var timer = FocusTimer()
        timer.start(at: t0, config: config)
        timer.pause(at: t0.addingTimeInterval(minutes(10)))
        // Time passing while paused does not count.
        #expect(timer.remaining(at: t0.addingTimeInterval(minutes(50)), config: config) == minutes(15))
        timer.start(at: t0.addingTimeInterval(minutes(50)), config: config)
        #expect(timer.remaining(at: t0.addingTimeInterval(minutes(55)), config: config) == minutes(10))
    }

    @Test func abandonResetsWithoutRecording() {
        var timer = FocusTimer()
        timer.start(at: t0, config: config)
        timer.abandon()
        #expect(timer.state == .idle)
        #expect(timer.phase == .focus)
        #expect(timer.tick(at: t0.addingTimeInterval(minutes(30)), config: config) == nil)
    }

    @Test func tickBeforeEndDoesNothing() {
        var timer = FocusTimer()
        timer.start(at: t0, config: config)
        #expect(timer.tick(at: t0.addingTimeInterval(minutes(24)), config: config) == nil)
        #expect(timer.phase == .focus)
    }

    @Test func completedFocusIsReportedOnceAndMovesToShortBreak() {
        var timer = FocusTimer()
        timer.start(at: t0, config: config)
        let done = timer.tick(at: t0.addingTimeInterval(minutes(26)), config: config)
        #expect(done == FocusCompletion(phase: .focus, startedAt: t0, endedAt: t0.addingTimeInterval(minutes(25))))
        #expect(timer.phase == .shortBreak)
        #expect(timer.state == .idle)
        #expect(timer.tick(at: t0.addingTimeInterval(minutes(27)), config: config) == nil)
    }

    @Test func startedAtSurvivesPauseAndResume() {
        var timer = FocusTimer()
        timer.start(at: t0, config: config)
        timer.pause(at: t0.addingTimeInterval(minutes(5)))
        timer.start(at: t0.addingTimeInterval(minutes(10)), config: config)
        let done = timer.tick(at: t0.addingTimeInterval(minutes(40)), config: config)
        #expect(done?.startedAt == t0)
        #expect(done?.endedAt == t0.addingTimeInterval(minutes(30)))
    }

    @Test func breakReturnsToFocus() {
        var timer = FocusTimer(phase: .shortBreak)
        timer.start(at: t0, config: config)
        let done = timer.tick(at: t0.addingTimeInterval(minutes(5)), config: config)
        #expect(done?.phase == .shortBreak)
        #expect(timer.phase == .focus)
    }

    @Test func everyFourthFocusIsFollowedByLongBreak() {
        var timer = FocusTimer()
        var now = t0
        var phases: [FocusPhase] = []
        for _ in 0..<8 {
            timer.start(at: now, config: config)
            now = now.addingTimeInterval(minutes(30))
            _ = timer.tick(at: now, config: config)
            phases.append(timer.phase)
        }
        #expect(phases == [.shortBreak, .focus, .shortBreak, .focus, .shortBreak, .focus, .longBreak, .focus])
    }

    @Test func skipBreakGoesStraightToFocus() {
        var timer = FocusTimer(phase: .longBreak)
        timer.skip()
        #expect(timer.phase == .focus)
        #expect(timer.state == .idle)
    }

    @Test func timerStateRoundTripsThroughCodable() throws {
        var timer = FocusTimer()
        timer.start(at: t0, config: config)
        let data = try JSONEncoder().encode(timer)
        #expect(try JSONDecoder().decode(FocusTimer.self, from: data) == timer)
    }

    @Test func endDateOnlyWhileRunning() {
        var timer = FocusTimer()
        #expect(timer.endDate == nil)
        timer.start(at: t0, config: config)
        #expect(timer.endDate == t0.addingTimeInterval(minutes(25)))
        timer.pause(at: t0)
        #expect(timer.endDate == nil)
    }
}
