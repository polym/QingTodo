import QingCore
import SwiftData
import SwiftUI
import UIKit

/// Triage mode (ideas EXPERIENCE.md, Component Patterns "整理模式"): pending ideas one card at
/// a time, oldest first, each kept, converted or deleted with one button. Every step can be
/// undone in turn; the last toast still running goes back to the list on close.
struct TriageView: View {
    let ideas: [Idea]
    let colorOf: (Idea) -> GoalColor
    /// Called on close with the last toast if it has not expired, and the undo behind it.
    let onClose: (UndoToast?, (() -> Void)?) -> Void

    typealias Outcome = TriageSession<UUID>.Outcome

    @Environment(\.modelContext) private var context
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

    @State private var session: TriageSession<UUID>
    /// Undo for each recorded step, parallel to `session.steps`.
    @State private var undos: [() -> Void] = []
    @State private var feedback = CompletionFeedback()
    /// Set while the current card flies out; buttons are disabled until it lands.
    @State private var flying: Outcome?
    @AccessibilityFocusState private var cardFocused: Bool
    @AccessibilityFocusState private var endFocused: Bool

    init(ideas: [Idea], colorOf: @escaping (Idea) -> GoalColor, onClose: @escaping (UndoToast?, (() -> Void)?) -> Void) {
        self.ideas = ideas
        self.colorOf = colorOf
        self.onClose = onClose
        _session = State(initialValue: TriageSession(queue: ideas.map(\.id)))
    }

    private func idea(_ id: UUID?) -> Idea? { ideas.first { $0.id == id } }

    private var nextIdea: Idea? {
        let next = session.steps.count + 1
        return next < session.queue.count ? idea(session.queue[next]) : nil
    }

    var body: some View {
        VStack(spacing: 0) {
            topBar
            ProgressView(value: session.progress)
                .progressViewStyle(.linear)
                .tint(Color.goalInk)
                .padding(.top, 12)
                .accessibilityHidden(true)
            if let current = idea(session.current) {
                cards(current)
                    .padding(.vertical, 20)
                ToastSlot(feedback: feedback, autoFocus: false)
                buttons(current)
            } else {
                endPage
            }
        }
        .padding(.horizontal, 18)
        .padding(.top, 12)
        .padding(.bottom, 16)
        .background(Color.goalPage.ignoresSafeArea())
        .accessibilityAction(.escape, close)
        .sensoryFeedback(.impact(weight: .light), trigger: session.steps.count)
        .sensoryFeedback(.success, trigger: session.isFinished) { _, finished in finished }
        .task { await focusCard() }
    }

    // MARK: Parts

    private var topBar: some View {
        HStack {
            Button(action: close) {
                Image(systemName: "xmark")
                    .font(.body.weight(.bold))
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .keyboardShortcut(.cancelAction)
            .accessibilityLabel("退出整理")
            .accessibilityIdentifier("triageClose")
            if session.canUndo {
                undoButton
            }
            Spacer()
            Text("整理闪念")
                .font(.headline.weight(.heavy))
                .accessibilityAddTraits(.isHeader)
            Spacer()
            Text(session.progressText)
                .font(.subheadline.monospacedDigit())
                .fontDesign(.rounded)
                .foregroundStyle(Color.goalInkSecondary)
                .frame(minWidth: 44, alignment: .trailing)
                .accessibilityHidden(true)
        }
        .foregroundStyle(Color.goalInk)
    }

    private var undoButton: some View {
        Button("撤销", action: undoLast)
            .font(.subheadline.weight(.semibold))
            .frame(minWidth: 44, minHeight: 44)
            .disabled(flying != nil)
            .keyboardShortcut("z", modifiers: .command)
            .accessibilityIdentifier("triageUndo")
    }

    private func cards(_ current: Idea) -> some View {
        ZStack {
            // The next card peeks out behind; decoration only.
            if let next = nextIdea, !typeSize.isAccessibilitySize {
                RoundedRectangle(cornerRadius: 30, style: .continuous)
                    .fill(Color.goal(colorOf(next)))
                    .opacity(reduceTransparency ? 1 : 0.7)
                    .scaleEffect(0.94)
                    .offset(y: 14)
                    .accessibilityHidden(true)
            }
            card(current)
                .offset(flyOffset)
                .rotationEffect(.degrees(flyRotation))
                .opacity(flying != nil && reduceMotion ? 0 : 1)
        }
    }

    private func card(_ idea: Idea) -> some View {
        let time = IdeaRules.relativeTime(idea.createdAt, now: .now)
        return VStack(alignment: .leading, spacing: 12) {
            if typeSize.isAccessibilitySize { timeText(time) }
            ScrollView {
                Text(idea.text)
                    .font(.title2.weight(.black))
                    .lineSpacing(5)
                    .foregroundStyle(Color.goalInk)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollBounceBehavior(.basedOnSize)
            if !typeSize.isAccessibilitySize { timeText(time) }
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 26)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color.goal(colorOf(idea)), in: RoundedRectangle(cornerRadius: 30, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(idea.text)
        .accessibilityValue(session.cardValue)
        .accessibilityFocused($cardFocused)
        .accessibilityAction(named: "撤销上一步") { if session.canUndo { undoLast() } }
        .accessibilityIdentifier("triageCard")
    }

    private func timeText(_ time: String) -> some View {
        Text(time)
            .font(.footnote)
            .foregroundStyle(Color.goalInkSecondary)
    }

    @ViewBuilder
    private func buttons(_ current: Idea) -> some View {
        let keep = triageButton("留着", systemImage: "pin", key: "1", id: "triageKeep") { handle(.keep, current) }
        let convert = triageButton("转入收集箱", systemImage: "tray.and.arrow.down", key: "2", id: "triageConvert", main: true) {
            handle(.convert, current)
        }
        let delete = triageButton("删除", systemImage: "trash", key: "3", id: "triageDelete") { handle(.delete, current) }
        if typeSize.isAccessibilitySize {
            VStack(spacing: 10) { convert; keep; delete }
        } else {
            HStack(spacing: 10) {
                keep
                convert
                delete
            }
        }
    }

    private func triageButton(
        _ title: String, systemImage: String, key: KeyEquivalent, id: String, main: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(spacing: 3) {
                Image(systemName: systemImage).font(.body.weight(.semibold)).accessibilityHidden(true)
                Text(title).font(.subheadline.weight(.heavy))
            }
            .foregroundStyle(main ? Color.onGoalAction : Color.goalInk)
            .frame(maxWidth: .infinity, minHeight: 58)
            .padding(.vertical, 4)
            .background(main ? Color.goalAction : Color.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay {
                if contrast == .increased && !main {
                    RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Color.goalInkSecondary, lineWidth: 1)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(flying != nil)
        .keyboardShortcut(key, modifiers: [])
        .accessibilityLabel(title)
        .accessibilityIdentifier(id)
    }

    private var endPage: some View {
        VStack(spacing: 10) {
            Spacer()
            Text("🌿").font(.system(size: 54)).accessibilityHidden(true)
            Text("都整理好了")
                .font(.title2.weight(.black))
                .accessibilityAddTraits(.isHeader)
                .accessibilityFocused($endFocused)
            Text(session.summary)
                .font(.subheadline)
                .foregroundStyle(Color.goalInkSecondary)
            HStack(spacing: 24) {
                undoButton
                Button("完成", action: close)
                    .font(.headline.weight(.heavy))
                    .frame(minWidth: 44, minHeight: 44)
                    .accessibilityIdentifier("triageDone")
            }
            .padding(.top, 8)
            Spacer()
        }
        .foregroundStyle(Color.goalInk)
        .frame(maxWidth: .infinity)
        .multilineTextAlignment(.center)
    }

    // MARK: Motion

    private var flyOffset: CGSize {
        guard let flying, !reduceMotion else { return .zero }
        switch flying {
        case .keep: return CGSize(width: -600, height: 0)
        case .delete: return CGSize(width: 600, height: 0)
        case .convert: return CGSize(width: 0, height: -1000)
        }
    }

    private var flyRotation: Double {
        guard let flying, !reduceMotion else { return 0 }
        return flying == .keep ? -12 : flying == .delete ? 12 : 0
    }

    // MARK: Actions

    private func handle(_ outcome: Outcome, _ idea: Idea) {
        guard flying == nil, idea.id == session.current else { return }
        let animation: Animation = reduceMotion ? .easeOut(duration: 0.2) : .easeIn(duration: 0.35)
        withAnimation(animation, completionCriteria: .logicallyComplete) {
            flying = outcome
        } completion: {
            apply(outcome, to: idea)
            flying = nil
        }
    }

    private func apply(_ outcome: Outcome, to idea: Idea) {
        let previous = idea.status
        let undo: () -> Void
        switch outcome {
        case .keep:
            idea.apply(.keep)
            undo = { idea.status = previous }
        case .convert:
            guard let task = IdeaStore.convert(idea, in: context) else { return }
            undo = { [context] in
                idea.task = nil
                idea.status = previous
                context.delete(task)
            }
        case .delete:
            idea.deletedAt = .now
            undo = { idea.deletedAt = nil }
        }
        session.record(outcome, for: idea.id)
        undos.append(undo)
        feedback.show(outcome.message, announces: false) { undoLast() }
        announce(outcome.message)
        Task { await focusCard() }
    }

    private func undoLast() {
        guard flying == nil, session.undoLast() != nil, let undo = undos.popLast() else { return }
        withAnimation { undo() }
        Task { await focusCard() }
    }

    private func close() {
        // Hand the last toast to the list so an undo the user was about to reach is not lost.
        if let toast = feedback.toast, feedback.canUndo, !toast.isExpired(at: .now), let undo = undos.last {
            onClose(toast, undo)
        } else {
            onClose(nil, nil)
        }
    }

    private func announce(_ message: String) {
        var text = AttributedString(message)
        text.accessibilitySpeechAnnouncementPriority = .high
        AccessibilityNotification.Announcement(text).post()
    }

    /// Speak the action first, then move focus, so the card's text is read once.
    private func focusCard() async {
        guard UIAccessibility.isVoiceOverRunning else { return }
        try? await Task.sleep(for: .milliseconds(300))
        if session.isFinished { endFocused = true } else { cardFocused = true }
    }
}
