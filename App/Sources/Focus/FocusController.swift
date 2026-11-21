import Foundation
import QingCore
import SwiftData
import UserNotifications

/// The one focus session of the app. Started from a task card, the task edit panel or a
/// focus-measured goal; shown full screen, or as a bar above the tab bar while it runs.
/// The timer is stored as an end timestamp (see `FocusTimer`), so it survives backgrounding,
/// relaunch and the lock screen's pause button, which runs `FocusIntentBridge` in the app.
@MainActor
@Observable
final class FocusController {
    static let shared = FocusController()

    /// Set at launch; finished focus sessions and goal check-ins are written here.
    @ObservationIgnored var container: ModelContainer?
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private var polling: Task<Void, Never>?
    /// Off in unit tests, which must not put real Live Activities on the device.
    @ObservationIgnored private let showsLiveActivity: Bool

    private(set) var timer: FocusTimer
    private(set) var target: FocusTarget?
    /// The full-screen focus page.
    var isPresented = false
    /// What the last finished focus counted toward, until the next one starts.
    private(set) var result: String?
    /// Sessions and seconds per task or goal id, for card badges and the edit panel.
    private(set) var totals: [UUID: FocusTaskTotal] = [:]

    init(defaults: UserDefaults = .standard, showsLiveActivity: Bool = true) {
        self.defaults = defaults
        self.showsLiveActivity = showsLiveActivity
        timer = defaults.data(forKey: Keys.timer).flatMap { try? JSONDecoder().decode(FocusTimer.self, from: $0) } ?? FocusTimer()
        target = defaults.data(forKey: Keys.target).flatMap { try? JSONDecoder().decode(FocusTarget.self, from: $0) }
    }

    /// Durations are shared with the Settings page.
    var config: FocusConfig {
        func minutes(_ key: String, _ fallback: Int) -> Int {
            defaults.object(forKey: key) == nil ? fallback : defaults.integer(forKey: key)
        }
        return FocusConfig(
            focusMinutes: minutes("focusMinutes", 25),
            shortBreakMinutes: minutes("shortBreakMinutes", 5),
            longBreakMinutes: minutes("longBreakMinutes", 15)
        )
    }

    /// A phase is running or paused; only one session at a time.
    var isBusy: Bool { timer.state != .idle }

    func isFocusing(on id: UUID) -> Bool { isBusy && target?.id == id }

    /// The task or goal the session counts toward, if it still exists.
    var targetItem: TaskItem? {
        guard let id = target?.id, let context = container?.mainContext else { return nil }
        let match = id
        return try? context.fetch(FetchDescriptor<TaskItem>(predicate: #Predicate { $0.id == match && $0.deletedAt == nil })).first
    }

    // MARK: Actions

    /// Shows the focus page for `next`. While another session runs, shows that one instead.
    func open(_ next: FocusTarget) {
        if !isBusy && target != next {
            target = next
            // Back to focus, keeping the count that schedules the long break.
            if timer.phase != .focus { timer.skip() }
            result = nil
            save()
        }
        isPresented = true
    }

    /// Starts the idle phase or resumes a paused one.
    func start(at now: Date = .now) {
        if timer.phase == .focus { result = nil }
        timer.start(at: now, config: config)
        changed()
    }

    func pause(at now: Date = .now) {
        timer.pause(at: now)
        changed()
    }

    /// Stops without recording, like the old focus tab.
    func abandon() {
        timer.abandon()
        changed()
    }

    func skipBreak() {
        timer.skip()
        changed()
    }

    /// Hides the page. A session that is not running ends here: the target is let go and a
    /// waiting break is skipped.
    func close() {
        isPresented = false
        guard !isBusy else { return }
        timer.skip()
        target = nil
        result = nil
        changed()
    }

    /// Advances a finished phase and records a finished focus. Called while the app is in the
    /// foreground and whenever it becomes active, so a phase that ended in the background or
    /// on the lock screen is recorded at its real end time.
    func tick(at now: Date = .now) {
        guard let done = timer.tick(at: now, config: config) else {
            // After a relaunch nothing has started polling a timer that is still running.
            if timer.state == .running && polling == nil { poll() }
            return
        }
        if done.phase == .focus { record(done) }
        changed()
    }

    // MARK: Recording

    private func record(_ done: FocusCompletion) {
        guard let context = container?.mainContext else { return }
        let item = targetItem
        context.insert(FocusSession(
            taskId: item?.id, startedAt: done.startedAt, endedAt: done.endedAt, durationSeconds: done.durationSeconds
        ))
        var minutes: Int?
        if let item, target?.kind == .goal, item.canFocusAsGoal {
            let amount = FocusRules.checkInMinutes(durationSeconds: done.durationSeconds)
            if (try? TaskStore.checkIn(item, amount: amount, at: done.endedAt, in: context)) != nil { minutes = amount }
        }
        try? context.save()
        if let item {
            // A goal finished during the focus no longer takes check-ins.
            result = target?.kind == .goal && minutes == nil
                ? FocusRules.notCountedText(target: item.title)
                : FocusRules.resultText(target: item.title, goalMinutes: minutes)
        }
        refreshTotals()
    }

    func refreshTotals() {
        guard let context = container?.mainContext,
              let sessions = try? context.fetch(FetchDescriptor<FocusSession>()) else { return }
        let entries = sessions.map { FocusEntry(taskId: $0.taskId, endedAt: $0.endedAt, durationSeconds: $0.durationSeconds) }
        totals = Dictionary(uniqueKeysWithValues: FocusStats.byTask(entries).map { ($0.taskId, $0) })
    }

    // MARK: Side effects

    private func changed() {
        save()
        FocusNotifier.cancel()
        if timer.state == .running { FocusNotifier.schedule(phase: timer.phase, at: timer.endDate) }
        if showsLiveActivity { FocusActivity.sync(self) }
        poll()
    }

    /// While running, checks twice a second so a phase that ends on screen is recorded promptly.
    private func poll() {
        polling?.cancel()
        polling = nil
        guard timer.state == .running else { return }
        polling = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(500))
                guard let self else { return }
                self.tick()
            }
        }
    }

    private func save() {
        defaults.set(try? JSONEncoder().encode(timer), forKey: Keys.timer)
        if let target {
            defaults.set(try? JSONEncoder().encode(target), forKey: Keys.target)
        } else {
            defaults.removeObject(forKey: Keys.target)
        }
    }

    private enum Keys {
        // Same key as the old focus tab, so a running timer survives the update.
        static let timer = "focusTimerState"
        static let target = "focusTarget"
    }
}

/// Local notification for the end of the running phase.
@MainActor
enum FocusNotifier {
    static let identifier = "focus.end"

    static func schedule(phase: FocusPhase, at endDate: Date?) {
        guard let endDate, !ProcessInfo.processInfo.arguments.contains("-uiTesting") else { return }
        let interval = endDate.timeIntervalSinceNow
        guard interval > 1 else { return }
        Task {
            let center = UNUserNotificationCenter.current()
            if await center.notificationSettings().authorizationStatus == .notDetermined {
                _ = try? await center.requestAuthorization(options: [.alert, .sound])
            }
            let content = UNMutableNotificationContent()
            content.title = phase == .focus ? "专注完成" : "休息结束"
            content.body = phase == .focus ? "打开轻待办记录这个番茄，休息一下吧" : "开始下一个专注"
            content.sound = .default
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
            try? await center.add(UNNotificationRequest(identifier: identifier, content: content, trigger: trigger))
        }
    }

    static func cancel() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [identifier])
    }
}

extension FocusPhase {
    var title: String {
        switch self {
        case .focus: "专注"
        case .shortBreak: "短休息"
        case .longBreak: "长休息"
        }
    }
}
