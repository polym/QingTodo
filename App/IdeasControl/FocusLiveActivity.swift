import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

/// The running focus on the lock screen and in the Dynamic Island. The app starts, updates and
/// ends it (`FocusActivity`); the system draws the countdown from `endsAt`, so nothing needs to
/// run while the phone is locked. Once the phase is over the card goes stale and asks the user
/// to open the app, which records the focus at its real end time.
struct FocusLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: FocusActivityAttributes.self) { context in
            LockScreenCard(context: context)
                .activityBackgroundTint(Color.black.opacity(0.55))
                .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Badge(attributes: context.attributes).padding(.leading, 4)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Countdown(state: context.state, isStale: context.isStale)
                        .font(.title2.weight(.bold))
                        .frame(maxWidth: 110, alignment: .trailing)
                }
                DynamicIslandExpandedRegion(.center) {
                    Text(context.attributes.title).font(.headline).lineLimit(1)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    Controls(state: context.state, isStale: context.isStale)
                }
            } compactLeading: {
                Badge(attributes: context.attributes, size: 22)
            } compactTrailing: {
                Countdown(state: context.state, isStale: context.isStale)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(Self.lime)
                    .frame(maxWidth: 48)
            } minimal: {
                Badge(attributes: context.attributes, size: 22)
            }
        }
    }

    static let lime = Color(red: 0xC8 / 255, green: 0xF1 / 255, blue: 0x69 / 255)
}

private struct LockScreenCard: View {
    let context: ActivityViewContext<FocusActivityAttributes>

    var body: some View {
        let state = context.state
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Badge(attributes: context.attributes)
                VStack(alignment: .leading, spacing: 1) {
                    Text(context.attributes.title).font(.headline).lineLimit(1)
                    Text(subtitle).font(.caption).opacity(0.75).lineLimit(1)
                }
                Spacer(minLength: 4)
                Countdown(state: state, isStale: context.isStale)
                    .font(.system(size: 32, weight: .bold, design: .rounded))
                    .frame(maxWidth: 120, alignment: .trailing)
            }
            Progress(state: state, isStale: context.isStale)
            Controls(state: state, isStale: context.isStale)
        }
        .foregroundStyle(.white)
        .padding(14)
    }

    private var subtitle: String {
        if context.isStale { return context.state.isFocus ? "番茄完成了，打开轻待办记录" : "休息结束" }
        if context.state.pausedRemaining != nil { return "已暂停" }
        return context.state.isFocus ? context.attributes.outcome : context.state.phaseTitle
    }
}

/// Goal icon, or a timer for a task, on the goal color.
private struct Badge: View {
    let attributes: FocusActivityAttributes
    var size: CGFloat = 36

    var body: some View {
        let tint = attributes.tint
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.28)
                .fill(Color(red: Double(tint >> 16 & 0xFF) / 255, green: Double(tint >> 8 & 0xFF) / 255, blue: Double(tint & 0xFF) / 255))
            if let icon = attributes.icon {
                Text(icon).font(.system(size: size * 0.55))
            } else {
                Image(systemName: "timer").font(.system(size: size * 0.5, weight: .bold)).foregroundStyle(.white)
            }
        }
        .frame(width: size, height: size)
    }
}

private struct Countdown: View {
    let state: FocusActivityAttributes.ContentState
    let isStale: Bool

    var body: some View {
        Group {
            if isStale {
                Image(systemName: "checkmark")
            } else if let end = state.endsAt {
                Text(timerInterval: Date.now...max(end, .now), countsDown: true)
            } else {
                Text(Self.clock(state.pausedRemaining ?? state.duration))
            }
        }
        .monospacedDigit()
        .multilineTextAlignment(.trailing)
    }

    static func clock(_ seconds: TimeInterval) -> String {
        let total = Int(seconds.rounded(.up))
        return String(format: "%02d:%02d", total / 60, total % 60)
    }
}

private struct Progress: View {
    let state: FocusActivityAttributes.ContentState
    let isStale: Bool

    var body: some View {
        Group {
            if !isStale, let end = state.endsAt {
                ProgressView(timerInterval: end.addingTimeInterval(-state.duration)...end, countsDown: false) {
                    EmptyView()
                } currentValueLabel: {
                    EmptyView()
                }
            } else {
                ProgressView(value: isStale ? 1 : 1 - (state.pausedRemaining ?? state.duration) / max(state.duration, 1))
            }
        }
        .tint(FocusLiveActivity.lime)
    }
}

/// Pause or resume, and give up. Hidden once the phase is over.
private struct Controls: View {
    let state: FocusActivityAttributes.ContentState
    let isStale: Bool

    var body: some View {
        if !isStale {
            HStack(spacing: 8) {
                if state.endsAt == nil {
                    Button(intent: ResumeFocusIntent()) { Label("继续", systemImage: "play.fill").frame(maxWidth: .infinity) }
                } else {
                    Button(intent: PauseFocusIntent()) { Label("暂停", systemImage: "pause.fill").frame(maxWidth: .infinity) }
                }
                Button(intent: AbandonFocusIntent()) { Text("放弃").frame(maxWidth: .infinity) }
            }
            .font(.subheadline.weight(.bold))
            .buttonStyle(.bordered)
            .tint(.white)
        }
    }
}
