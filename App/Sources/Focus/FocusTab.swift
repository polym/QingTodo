import QingCore
import SwiftData
import SwiftUI
import UserNotifications

/// Pomodoro timer. State is persisted as an end timestamp, so it survives
/// backgrounding and relaunch (see `FocusTimer`).
struct FocusTab: View {
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase
    @Query(filter: #Predicate<TaskItem> { $0.statusRaw == "open" && $0.deletedAt == nil && $0.kindRaw == "task" }, sort: \TaskItem.sortOrder)
    private var openTasks: [TaskItem]

    // Durations are shared with the Settings page.
    @AppStorage("focusMinutes") private var focusMinutes = 25
    @AppStorage("shortBreakMinutes") private var shortBreakMinutes = 5
    @AppStorage("longBreakMinutes") private var longBreakMinutes = 15
    @AppStorage("focusTimerState") private var timerData = Data()
    @AppStorage("focusTaskID") private var focusTaskID = ""

    private var config: FocusConfig {
        FocusConfig(focusMinutes: focusMinutes, shortBreakMinutes: shortBreakMinutes, longBreakMinutes: longBreakMinutes)
    }

    private var timer: FocusTimer {
        get { (try? JSONDecoder().decode(FocusTimer.self, from: timerData)) ?? FocusTimer() }
        nonmutating set { timerData = (try? JSONEncoder().encode(newValue)) ?? Data() }
    }

    private var linkedTask: TaskItem? {
        openTasks.first { $0.id.uuidString == focusTaskID }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 32) {
                Text(timer.phase.title)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(timer.phase == .focus ? Color.accentColor : .green)
                    .accessibilityIdentifier("focusPhase")

                TimelineView(.periodic(from: .now, by: 1)) { context in
                    let remaining = timer.remaining(at: context.date, config: config)
                    TimerRing(
                        progress: 1 - remaining / config.duration(of: timer.phase),
                        remaining: remaining,
                        tint: timer.phase == .focus ? .accentColor : .green
                    )
                }
                .frame(width: 260, height: 260)

                taskPicker
                controls
                Spacer()
            }
            .padding(.top, 24)
            .padding(.horizontal)
            .navigationTitle("专注")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink {
                        FocusStatsView()
                    } label: {
                        Image(systemName: "chart.bar")
                    }
                    .accessibilityLabel("专注统计")
                    .accessibilityIdentifier("focusStats")
                }
            }
        }
        // Poll while running so a phase that ends in the foreground is recorded promptly.
        .task(id: timer.state) {
            while timer.state == .running && !Task.isCancelled {
                handleTick()
                try? await Task.sleep(for: .milliseconds(500))
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { handleTick() }
        }
    }

    // MARK: Controls

    @ViewBuilder
    private var controls: some View {
        HStack(spacing: 20) {
            switch timer.state {
            case .idle:
                primaryButton(timer.phase == .focus ? "开始专注" : "开始休息", systemImage: "play.fill") { start() }
                if timer.phase != .focus {
                    Button("跳过休息") { update { $0.skip() } }
                        .accessibilityIdentifier("skipBreak")
                }
            case .running:
                primaryButton("暂停", systemImage: "pause.fill") { pause() }
                Button("放弃", role: .destructive) { abandon() }
                    .accessibilityIdentifier("abandonFocus")
            case .paused:
                primaryButton("继续", systemImage: "play.fill") { start() }
                Button("放弃", role: .destructive) { abandon() }
                    .accessibilityIdentifier("abandonFocus")
            }
        }
    }

    private func primaryButton(_ title: String, systemImage: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: systemImage)
                .font(.headline)
                .padding(.horizontal, 28)
                .padding(.vertical, 14)
                .background(Capsule().fill(Color.accentColor))
                .foregroundStyle(.white)
        }
        .accessibilityIdentifier("focusPrimary")
    }

    private var taskPicker: some View {
        Menu {
            Button("不关联任务") { focusTaskID = "" }
            ForEach(openTasks) { task in
                Button(task.title) { focusTaskID = task.id.uuidString }
            }
        } label: {
            Label(linkedTask?.title ?? "选择关联任务", systemImage: "link")
                .lineLimit(1)
                .foregroundStyle(linkedTask == nil ? .secondary : .primary)
        }
        .disabled(timer.state != .idle || timer.phase != .focus)
        .accessibilityIdentifier("focusTaskPicker")
    }

    // MARK: Actions

    private func update(_ change: (inout FocusTimer) -> Void) {
        var t = timer
        change(&t)
        timer = t
    }

    private func start() {
        update { $0.start(at: .now, config: config) }
        FocusNotifier.schedule(phase: timer.phase, at: timer.endDate)
    }

    private func pause() {
        update { $0.pause(at: .now) }
        FocusNotifier.cancel()
    }

    private func abandon() {
        update { $0.abandon() }
        FocusNotifier.cancel()
    }

    /// Advances a finished phase and records completed focus.
    private func handleTick() {
        var t = timer
        guard let done = t.tick(at: .now, config: config) else { return }
        timer = t
        if done.phase == .focus {
            context.insert(FocusSession(
                taskId: linkedTask?.id,
                startedAt: done.startedAt,
                endedAt: done.endedAt,
                durationSeconds: done.durationSeconds
            ))
        }
    }
}

private struct TimerRing: View {
    let progress: Double
    let remaining: TimeInterval
    let tint: Color

    /// Scales with Dynamic Type; capped so the digits still fit inside the ring.
    @ScaledMetric(relativeTo: .largeTitle) private var digitSize: CGFloat = 56

    var body: some View {
        ZStack {
            Circle().stroke(Color(.secondarySystemBackground), lineWidth: 14)
            Circle()
                .trim(from: 0, to: max(min(progress, 1), 0))
                .stroke(tint, style: StrokeStyle(lineWidth: 14, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text(Self.format(remaining))
                .font(.system(size: min(digitSize, 72), weight: .light, design: .rounded).monospacedDigit())
                .minimumScaleFactor(0.5)
                .lineLimit(1)
                .padding(.horizontal, 24)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("剩余时间")
        .accessibilityValue(Self.spoken(remaining))
        .accessibilityIdentifier("focusRemaining")
    }

    static func format(_ seconds: TimeInterval) -> String {
        let total = Int(seconds.rounded(.up))
        return String(format: "%02d:%02d", total / 60, total % 60)
    }

    static func spoken(_ seconds: TimeInterval) -> String {
        let total = Int(seconds.rounded(.up))
        return "\(total / 60) 分 \(total % 60) 秒"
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
            content.body = phase == .focus ? "休息一下吧" : "开始下一个专注"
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
