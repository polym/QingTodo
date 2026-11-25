import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

/// The running focus on the lock screen and in the Dynamic Island
/// (`_bmad-output/planning-artifacts/prototypes/focus-live-activity-v2.html`). The app starts,
/// updates and ends it (`FocusActivity`); the system draws the countdown and the bars from
/// `endsAt`, so nothing needs to run while the phone is locked. Once the phase is over the
/// card goes stale and asks the user to open the app, which records the focus at its real end
/// time. Tapping anywhere on the card opens the app.
struct FocusLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: FocusActivityAttributes.self) { context in
            LockScreenCard(context: context)
                .activityBackgroundTint(Palette.ink.opacity(0.82))
                .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            let phase = Phase(context)
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    ProgressRing(context: context, size: 40).padding(.leading, 4)
                }
                DynamicIslandExpandedRegion(.center) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(context.attributes.title).font(.subheadline.weight(.bold)).lineLimit(1)
                        Text(islandSubtitle(context, phase)).font(.caption).foregroundStyle(Palette.inkSecondary).lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Countdown(state: context.state, phase: phase)
                        .font(.system(size: 28, weight: .heavy, design: .rounded))
                        .frame(maxWidth: 104, alignment: .trailing)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    if phase == .stale {
                        OpenButton().padding(.top, 6)
                    } else {
                        HStack(spacing: 10) {
                            PhaseBar(state: context.state, phase: phase)
                            Controls(phase: phase)
                        }
                        .padding(.top, 6)
                    }
                }
            } compactLeading: {
                ProgressRing(context: context, size: 24)
            } compactTrailing: {
                Countdown(state: context.state, phase: phase)
                    .font(.caption.weight(.heavy))
                    .foregroundStyle(Palette.lime)
                    .frame(maxWidth: 48)
            } minimal: {
                ProgressRing(context: context, size: 24)
            }
        }
    }

    private func islandSubtitle(_ context: ActivityViewContext<FocusActivityAttributes>, _ phase: Phase) -> String {
        let a = context.attributes
        switch phase {
        case .stale: return "完成一个番茄，打开记录"
        case .rest: return "休息中"
        case .paused: return "已暂停"
        case .focus:
            if let done = a.goalDone, let total = a.goalTotal { return "+\(a.focusMinutes) 分钟 · \(done)/\(total)" }
            return "完成后记到这个任务"
        }
    }
}

/// What the card shows; a break that ran out is "stale" too.
private enum Phase {
    case focus, paused, rest, stale

    init(_ context: ActivityViewContext<FocusActivityAttributes>) {
        if context.isStale { self = .stale }
        else if context.state.pausedRemaining != nil { self = .paused }
        else if !context.state.isFocus { self = .rest }
        else { self = .focus }
    }
}

private enum Palette {
    // Palette DESIGN.md, dark paper: warm ink ground, sunset orange while focusing,
    // its light tint during a break.
    static let ink = Color(hex: 0x2A2420)
    static let inkSecondary = Color(hex: 0xB8ADA3)
    static let lime = Color(hex: 0xFF8A5C)
    static let mint = Color(hex: 0xFFBFA3)
}

private extension Color {
    init(hex: UInt32) {
        self.init(red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
}

// MARK: Lock screen

private struct LockScreenCard: View {
    let context: ActivityViewContext<FocusActivityAttributes>

    var body: some View {
        let a = context.attributes
        let phase = Phase(context)
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Text(a.icon ?? "🍅").font(.subheadline)
                Text(a.title)
                    .font(.subheadline.weight(.bold))
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                PhasePill(phase: phase)
            }
            if phase == .stale {
                finished
            } else {
                HStack(spacing: 10) {
                    Countdown(state: context.state, phase: phase, alignment: .leading)
                        .font(.system(size: 46, weight: .heavy, design: .rounded))
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Controls(phase: phase)
                }
                .padding(.top, 6)
                if phase != .rest, let done = a.goalDone, let total = a.goalTotal {
                    GoalBar(state: context.state, phase: phase, done: done, total: total, gain: a.focusMinutes, tint: Color(hex: a.tint))
                        .padding(.top, 12)
                } else {
                    PhaseBar(state: context.state, phase: phase).padding(.top, 12)
                }
                footer(phase).padding(.top, 7)
            }
        }
        .foregroundStyle(.white)
        .padding(.leading, 16)
        .padding([.trailing, .top, .bottom], 14)
        .overlay(alignment: .leading) {
            Capsule().fill(Color(hex: a.tint)).frame(width: 4).padding(.vertical, 14)
        }
    }

    private var finished: some View {
        let a = context.attributes
        let what = a.goalDone != nil ? "「\(a.title)」会 +\(a.focusMinutes) 分钟" : "记到「\(a.title)」"
        let focus = context.state.isFocus
        return VStack(spacing: 12) {
            HStack(spacing: 12) {
                Image(systemName: "checkmark")
                    .font(.title2.weight(.black))
                    .foregroundStyle(Palette.ink)
                    .frame(width: 46, height: 46)
                    .background(Palette.lime, in: Circle())
                VStack(alignment: .leading, spacing: 2) {
                    Text(focus ? "完成一个番茄" : "休息结束").font(.title3.weight(.heavy))
                    Text(focus ? "打开轻待办后\(what)" : "打开轻待办开始下一个番茄")
                        .font(.caption)
                        .foregroundStyle(Palette.inkSecondary)
                        .lineLimit(2)
                }
                Spacer(minLength: 0)
            }
            OpenButton()
        }
        .padding(.top, 6)
    }

    @ViewBuilder
    private func footer(_ phase: Phase) -> some View {
        let a = context.attributes
        HStack {
            if phase == .rest {
                Text("休息一下，下一个番茄还记到「\(a.title)」").lineLimit(1)
            } else if let done = a.goalDone, let total = a.goalTotal {
                Text("完成后 +\(a.focusMinutes) 分钟")
                Spacer(minLength: 6)
                Text("\(done) → \(done + a.focusMinutes)").fontWeight(.bold).foregroundStyle(.white)
                    + Text(" / \(total) 分钟")
            } else {
                Text("完成后记到这个任务")
                Spacer(minLength: 6)
                if let n = a.sessionNumber { Text("第 \(n) 个番茄") }
            }
        }
        .font(.caption)
        .foregroundStyle(Palette.inkSecondary)
        .monospacedDigit()
    }
}

private struct PhasePill: View {
    let phase: Phase

    var body: some View {
        let (text, fill, ink): (String, Color, Color) = switch phase {
        case .focus: ("专注", Palette.lime, Palette.ink)
        case .rest: ("休息", Palette.mint, Palette.ink)
        case .paused: ("已暂停", .clear, .white)
        case .stale: ("已完成", Color.white.opacity(0.12), Palette.inkSecondary)
        }
        Text(text)
            .font(.caption2.weight(.heavy))
            .foregroundStyle(ink)
            .padding(.horizontal, 8)
            .padding(.vertical, 2)
            .background(fill, in: Capsule())
            .overlay {
                if phase == .paused { Capsule().strokeBorder(Palette.inkSecondary, lineWidth: 1.5) }
            }
    }
}

// MARK: Shared pieces

private struct Countdown: View {
    let state: FocusActivityAttributes.ContentState
    let phase: Phase
    /// The timer text takes the full width it is given, so it aligns itself.
    var alignment: TextAlignment = .trailing

    var body: some View {
        Group {
            if phase == .stale {
                Image(systemName: "checkmark")
            } else if let end = state.endsAt {
                Text(timerInterval: Date.now...max(end, .now), countsDown: true)
            } else {
                Text(Self.clock(state.pausedRemaining ?? state.duration))
            }
        }
        .monospacedDigit()
        .multilineTextAlignment(alignment)
        .lineLimit(1)
        .minimumScaleFactor(0.6)
        .opacity(phase == .paused ? 0.55 : 1)
    }

    static func clock(_ seconds: TimeInterval) -> String {
        let total = Int(seconds.rounded(.up))
        return String(format: "%02d:%02d", total / 60, total % 60)
    }
}

/// The phase's own progress: lime while focusing, mint during a break.
private struct PhaseBar: View {
    let state: FocusActivityAttributes.ContentState
    let phase: Phase

    var body: some View {
        Group {
            if phase != .stale, let end = state.endsAt {
                ProgressView(timerInterval: end.addingTimeInterval(-state.duration)...end, countsDown: false) {
                    EmptyView()
                } currentValueLabel: {
                    EmptyView()
                }
            } else {
                ProgressView(value: phase == .stale ? 1 : 1 - (state.pausedRemaining ?? state.duration) / max(state.duration, 1))
            }
        }
        .progressViewStyle(.linear)
        .tint(phase == .rest ? Palette.mint : Palette.lime)
        .scaleEffect(x: 1, y: 1.5, anchor: .center)
    }
}

/// A goal's minutes: what it had before this focus in the goal color, then the part this
/// tomato adds filling up in lime.
private struct GoalBar: View {
    let state: FocusActivityAttributes.ContentState
    let phase: Phase
    let done: Int
    let total: Int
    let gain: Int
    let tint: Color

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let base = width * min(Double(done) / Double(max(total, 1)), 1)
            let room = max(min(width * Double(gain) / Double(max(total, 1)), width - base), 0)
            ZStack(alignment: .leading) {
                Capsule().fill(Color.white.opacity(0.16))
                Capsule().fill(tint).frame(width: base)
                PhaseBar(state: state, phase: phase)
                    .frame(width: room)
                    .offset(x: base)
            }
        }
        .frame(height: 6)
        .clipShape(Capsule())
    }
}

/// Emoji (or a tomato for a task) inside a ring that fills with the phase.
private struct ProgressRing: View {
    let context: ActivityViewContext<FocusActivityAttributes>
    let size: CGFloat

    var body: some View {
        let phase = Phase(context)
        let state = context.state
        ZStack {
            Group {
                if phase != .stale, let end = state.endsAt {
                    ProgressView(timerInterval: end.addingTimeInterval(-state.duration)...end, countsDown: false) {
                        EmptyView()
                    } currentValueLabel: {
                        EmptyView()
                    }
                } else {
                    ProgressView(value: phase == .stale ? 1 : 1 - (state.pausedRemaining ?? state.duration) / max(state.duration, 1))
                }
            }
            .progressViewStyle(.circular)
            .tint(phase == .rest ? Palette.mint : Palette.lime)
            Text(context.attributes.icon ?? "🍅").font(.system(size: size * 0.45))
        }
        .frame(width: size, height: size)
    }
}

/// Round buttons: lime pause / resume, translucent give up; a break only offers skipping.
private struct Controls: View {
    let phase: Phase

    var body: some View {
        HStack(spacing: 8) {
            switch phase {
            case .focus:
                round(PauseFocusIntent(), "pause.fill", main: true, label: "暂停")
                round(AbandonFocusIntent(), "xmark", main: false, label: "放弃")
            case .paused:
                round(ResumeFocusIntent(), "play.fill", main: true, label: "继续")
                round(AbandonFocusIntent(), "xmark", main: false, label: "放弃")
            case .rest:
                round(SkipBreakIntent(), "forward.end.fill", main: true, label: "跳过休息")
            case .stale:
                EmptyView()
            }
        }
    }

    private func round(_ intent: some LiveActivityIntent, _ symbol: String, main: Bool, label: String) -> some View {
        Button(intent: intent) {
            Image(systemName: symbol)
                .font(.system(size: 16, weight: .heavy))
                .foregroundStyle(main ? Palette.ink : .white)
                .frame(width: 44, height: 44)
                .background(main ? Palette.lime : Color.white.opacity(0.14), in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

/// Looks like a button; the whole card opens the app, so it needs no action of its own.
private struct OpenButton: View {
    var body: some View {
        Text("打开记录")
            .font(.subheadline.weight(.heavy))
            .foregroundStyle(Palette.ink)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(Palette.lime, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}
