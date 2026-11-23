import ActivityKit
import Foundation
import QingCore

/// Keeps the lock screen Live Activity in step with `FocusController`: shown while a phase
/// runs or is paused, ended as soon as the session is idle. iOS 18 only, where the widget
/// extension that draws it exists. The countdown is drawn by the system from `endsAt`; at the
/// end the card goes stale (see `staleDate`) until the app opens and records the focus.
@MainActor
enum FocusActivity {
    /// Updates run one after another so a quick pause and resume cannot land out of order.
    private static var pending: Task<Void, Never>?

    static func sync(_ focus: FocusController) {
        guard #available(iOS 18, *), !ProcessInfo.processInfo.arguments.contains("-uiTesting") else { return }
        let wanted = snapshot(focus)
        let previous = pending
        pending = Task {
            await previous?.value
            await apply(wanted)
        }
    }

    private struct Snapshot: Sendable {
        let attributes: FocusActivityAttributes
        let content: ActivityContent<FocusActivityAttributes.ContentState>
    }

    private static func snapshot(_ focus: FocusController) -> Snapshot? {
        guard focus.isBusy, let target = focus.target, let item = focus.targetItem else { return nil }
        let isGoal = target.kind == .goal
        let config = focus.config
        let progress = isGoal ? item.goalProgress : nil
        let attributes = FocusActivityAttributes(
            targetID: target.id,
            title: item.title,
            icon: isGoal ? item.goalIcon : nil,
            tint: isGoal ? ColorTokens.Light.goalColors[item.goalColor.index] : ColorTokens.Light.goalLime,
            outcome: FocusRules.outcomeText(target: item.title, goalMinutes: isGoal ? config.focusMinutes : nil),
            focusMinutes: config.focusMinutes,
            goalDone: progress?.done,
            goalTotal: progress?.total,
            sessionNumber: isGoal ? nil : (focus.totals[target.id]?.count ?? 0) + 1
        )
        let timer = focus.timer
        let state = FocusActivityAttributes.ContentState(
            phaseTitle: timer.phase.title,
            isFocus: timer.phase == .focus,
            endsAt: timer.endDate,
            pausedRemaining: timer.state == .paused ? timer.remaining(at: .now, config: config) : nil,
            duration: config.duration(of: timer.phase)
        )
        return Snapshot(attributes: attributes, content: ActivityContent(state: state, staleDate: timer.endDate))
    }

    nonisolated private static func apply(_ wanted: Snapshot?) async {
        let current = Activity<FocusActivityAttributes>.activities
        guard let wanted else {
            for activity in current { await activity.end(nil, dismissalPolicy: .immediate) }
            return
        }
        if let same = current.first(where: { $0.attributes.targetID == wanted.attributes.targetID }) {
            await same.update(wanted.content)
            for other in current where other.id != same.id { await other.end(nil, dismissalPolicy: .immediate) }
            return
        }
        for activity in current { await activity.end(nil, dismissalPolicy: .immediate) }
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        _ = try? Activity.request(attributes: wanted.attributes, content: wanted.content, pushType: nil)
    }
}
