import QingCore
import SwiftUI

/// The full-screen pomodoro page, opened from a task or a focus-measured goal. Says where the
/// tomato goes, runs the timer of `FocusController`, and closes into the bar above the tab
/// bar while a phase runs.
struct FocusScreen: View {
    @Environment(FocusController.self) private var focus

    var body: some View {
        let item = focus.targetItem
        let isGoal = focus.target?.kind == .goal
        let phase = focus.timer.phase
        NavigationStack {
            VStack(spacing: 18) {
                if let item {
                    Text([isGoal ? item.goalIcon : nil, item.title].compactMap { $0 }.joined(separator: " "))
                        .font(.subheadline.weight(.heavy))
                        .lineLimit(1)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 7)
                        .background(Color.goalPage.opacity(0.6), in: Capsule())
                        .accessibilityLabel("专注对象：\(item.title)")
                        .accessibilityIdentifier("focusTarget")
                }
                Group {
                    if let result = focus.result {
                        Label(result, systemImage: "checkmark.circle.fill")
                            .accessibilityIdentifier("focusResult")
                    } else if let item, phase == .focus {
                        Text(FocusRules.outcomeText(target: item.title, goalMinutes: isGoal ? focus.config.focusMinutes : nil))
                            .accessibilityIdentifier("focusOutcome")
                    }
                }
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Color.goalInkSecondary)
                .multilineTextAlignment(.center)

                Text(phase.title)
                    .font(.title3.weight(.heavy))
                    .padding(.top, 8)
                    .accessibilityIdentifier("focusPhase")

                TimelineView(.periodic(from: .now, by: 1)) { context in
                    let remaining = focus.timer.remaining(at: context.date, config: focus.config)
                    TimerRing(progress: 1 - remaining / focus.config.duration(of: phase), remaining: remaining)
                }
                .frame(width: 260, height: 260)

                controls
                Spacer()
            }
            .foregroundStyle(Color.goalInk)
            .padding(.top, 12)
            .padding(.horizontal)
            .frame(maxWidth: .infinity)
            .background(background.ignoresSafeArea())
            .navigationTitle("专注")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(focus.isBusy ? "收起" : "关闭", systemImage: focus.isBusy ? "chevron.down" : "xmark") { focus.close() }
                        .accessibilityIdentifier("focusClose")
                }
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
    }

    private var background: Color {
        guard focus.target?.kind == .goal, let goal = focus.targetItem else { return Color.brandTint }
        return Color.goal(goal.goalColor)
    }

    @ViewBuilder
    private var controls: some View {
        HStack(spacing: 20) {
            switch focus.timer.state {
            case .idle:
                primaryButton(focus.timer.phase == .focus ? "开始专注" : "开始休息", systemImage: "play.fill") { focus.start() }
                if focus.timer.phase != .focus {
                    Button("跳过休息") { focus.skipBreak() }
                        .fontWeight(.semibold)
                        .accessibilityIdentifier("skipBreak")
                }
            case .running:
                primaryButton("暂停", systemImage: "pause.fill") { focus.pause() }
                Button("放弃", role: .destructive) { focus.abandon() }
                    .fontWeight(.semibold)
                    .accessibilityIdentifier("abandonFocus")
            case .paused:
                primaryButton("继续", systemImage: "play.fill") { focus.start() }
                Button("放弃", role: .destructive) { focus.abandon() }
                    .fontWeight(.semibold)
                    .accessibilityIdentifier("abandonFocus")
            }
        }
    }

    private func primaryButton(_ title: String, systemImage: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: systemImage)
                .font(.headline.weight(.heavy))
                .padding(.horizontal, 28)
                .padding(.vertical, 15)
                .background(Color.goalAction, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .foregroundStyle(Color.onGoalAction)
        }
        .accessibilityIdentifier("focusPrimary")
    }
}

private struct TimerRing: View {
    let progress: Double
    let remaining: TimeInterval

    /// Scales with Dynamic Type; capped so the digits still fit inside the ring.
    @ScaledMetric(relativeTo: .largeTitle) private var digitSize: CGFloat = 56

    var body: some View {
        ZStack {
            Circle().stroke(Color.goalInk.opacity(0.12), lineWidth: 14)
            Circle()
                .trim(from: 0, to: max(min(progress, 1), 0))
                .stroke(Color.goalInk, style: StrokeStyle(lineWidth: 14, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text(FocusFormat.clock(remaining))
                .font(.system(size: min(digitSize, 72), weight: .light, design: .rounded).monospacedDigit())
                .minimumScaleFactor(0.5)
                .lineLimit(1)
                .padding(.horizontal, 24)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("剩余时间")
        .accessibilityValue(FocusFormat.spoken(remaining))
        .accessibilityIdentifier("focusRemaining")
    }
}

enum FocusFormat {
    static func clock(_ seconds: TimeInterval) -> String {
        let total = Int(seconds.rounded(.up))
        return String(format: "%02d:%02d", total / 60, total % 60)
    }

    static func spoken(_ seconds: TimeInterval) -> String {
        let total = Int(seconds.rounded(.up))
        return "\(total / 60) 分 \(total % 60) 秒"
    }
}

/// What stands in for the focus page while a phase runs and the page is closed: target and
/// countdown above the tab bar. Tapping it opens the page again.
struct FocusMiniBar: View {
    @Environment(FocusController.self) private var focus

    var body: some View {
        let item = focus.targetItem
        Button { focus.isPresented = true } label: {
            HStack(spacing: 8) {
                Circle().fill(Color.goalLime).frame(width: 8, height: 8)
                Text(item.map { [focus.target?.kind == .goal ? $0.goalIcon : nil, $0.title].compactMap { $0 }.joined(separator: " ") } ?? "专注")
                    .lineLimit(1)
                Spacer(minLength: 4)
                FocusCountdown()
            }
            .font(.subheadline.weight(.bold))
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("回到专注：\(item?.title ?? "")")
        .accessibilityIdentifier("focusMiniBar")
    }
}

/// "17:37" counting down, or "已暂停".
struct FocusCountdown: View {
    @Environment(FocusController.self) private var focus

    var body: some View {
        Group {
            if let end = focus.timer.endDate, end > .now {
                Text(timerInterval: Date.now...end, countsDown: true)
            } else if focus.timer.state == .paused {
                Text("已暂停")
            } else {
                Text(FocusFormat.clock(0))
            }
        }
        .monospacedDigit()
    }
}
