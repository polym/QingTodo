import QingCore
import SwiftData
import SwiftUI

/// The two pages of the Ideas tab, switched in the navigation bar like the Goals tab.
enum IdeasSegment: Hashable {
    case pending, organized
}

/// The Ideas tab: write a passing thought down in one go, sort it out later
/// (docs/spec-ideas.md, ideas EXPERIENCE.md).
struct IdeasTab: View {
    @Environment(\.modelContext) private var context
    @Environment(\.ideasComposerRequest) private var composerRequest
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @Query(filter: #Predicate<Idea> { $0.deletedAt == nil }, sort: \Idea.createdAt, order: .reverse)
    private var ideas: [Idea]

    @State private var segment: IdeasSegment = .pending
    @State private var isSettingsPresented = false
    @State private var text = ""
    @State private var handledRequest = 0
    @State private var recordedCount = 0
    @State private var feedback = CompletionFeedback()
    /// The note whose action sheet is open.
    @State private var selectedIdea: Idea?
    /// An open triage round; set to present it. Carrying the queue in the item makes the
    /// cover build its view with it (with `isPresented` it kept the empty initial queue).
    @State private var triageRound: TriageRound?
    /// Where VoiceOver focus goes once the toast of the last action is gone.
    @State private var focusAfterToast: (acted: UUID, neighbor: UUID?)?
    @AccessibilityFocusState private var focusedNote: UUID?
    @AccessibilityFocusState private var overviewFocused: Bool
    @FocusState private var composerFocused: Bool
    @AccessibilityFocusState private var composerAccessibilityFocused: Bool

    var body: some View {
        NavigationStack {
            TimelineView(.everyMinute) { timeline in
                ScrollView { page(now: timeline.date) }
            }
            .scrollDismissesKeyboard(.interactively)
            .dismissesComposer(when: composerFocused) { composerFocused = false }
            .background(Color.goalPage.ignoresSafeArea())
            // Not displayed (the segmented switch takes its place) but names the bar.
            .navigationTitle("闪念")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) { segmentedSwitch }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button("设置", systemImage: "gearshape") { isSettingsPresented = true }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                    .accessibilityLabel("更多")
                    .accessibilityIdentifier("ideasMore")
                }
            }
            .sheet(isPresented: $isSettingsPresented) { SettingsView() }
            .sheet(item: $selectedIdea) { idea in
                IdeaActionSheet(idea: idea, color: color(of: idea), now: .now) { action in
                    selectedIdea = nil
                    perform(action, on: idea)
                }
            }
            .fullScreenCover(item: $triageRound) { round in
                TriageView(ideas: round.ideas, colorOf: color(of:)) { toast, undo in
                    triageRound = nil
                    if let toast, let undo { feedback.adopt(toast, undo: undo) }
                    overviewFocused = true
                }
            }
            .safeAreaInset(edge: .bottom) {
                VStack(spacing: 0) {
                    ToastSlot(feedback: feedback)
                    IdeaComposer(
                        text: $text,
                        focused: $composerFocused,
                        accessibilityFocused: $composerAccessibilityFocused,
                        onSubmit: record
                    )
                }
            }
            .onChange(of: feedback.toast == nil) { _, gone in
                if gone { moveFocusAfterToast() }
            }
        }
        .sensoryFeedback(.impact(weight: .light), trigger: recordedCount)
        // `.task(id:)` also runs when the view first appears, which `onChange` would miss on
        // the first switch to this tab. `handledRequest` keeps a reappearance (a closed sheet
        // or full-screen cover) from focusing again.
        .task(id: composerRequest.count) {
            guard composerRequest.count != handledRequest else { return }
            handledRequest = composerRequest.count
            segment = .pending
            await focusComposer(from: composerRequest.source)
        }
    }

    private func page(now: Date) -> some View {
        let pending = IdeaRules.pending(ideas)
        let organized = IdeaRules.organized(ideas)
        let shown = segment == .pending ? pending : organized
        return VStack(alignment: .leading, spacing: 10) {
            if segment == .pending {
                IdeasOverview(todayCount: IdeaRules.todayCount(ideas, now: now), pendingCount: pending.count, focus: $overviewFocused) {
                    composerFocused = false
                    triageRound = TriageRound(ideas: IdeaRules.triageQueue(ideas))
                }
            }
            if shown.isEmpty {
                Text(segment == .pending ? "想到什么就写下来，不用想清楚，回头再整理。" : "整理过的念头会放在这里。")
                    .font(.subheadline)
                    .foregroundStyle(Color.goalInkSecondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.top, segment == .pending ? 80 : 40)
                    .accessibilityIdentifier("ideasEmpty")
            }
            MasonryLayout(columns: typeSize.isAccessibilitySize ? 1 : 2, spacing: 10) {
                ForEach(shown) { idea in
                    IdeaNote(idea: idea, color: color(of: idea), now: now)
                        .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                        .onTapGesture { open(idea) }
                        .accessibilityAddTraits(.isButton)
                        .accessibilityHint("打开操作")
                        .accessibilityAction { open(idea) }
                        .modifier(IdeaNoteActions(idea: idea) { perform($0, on: idea) })
                        .accessibilityFocused($focusedNote, equals: idea.id)
                        .transition(reduceMotion ? .opacity : .move(edge: .top).combined(with: .opacity))
                }
            }
        }
        .padding(.horizontal, 13)
        .padding(.top, 4)
        .padding(.bottom, 16)
    }

    private var segmentedSwitch: some View {
        Picker("闪念页面", selection: $segment) {
            segmentLabel("待整理", count: IdeaRules.pendingCount(ideas)).tag(IdeasSegment.pending)
            segmentLabel("已整理", count: IdeaRules.organized(ideas).count).tag(IdeasSegment.organized)
        }
        .pickerStyle(.segmented)
        .fixedSize()
        .accessibilityIdentifier("ideasSegment")
    }

    private func segmentLabel(_ title: String, count: Int) -> some View {
        Text("\(title) \(count)")
            .accessibilityLabel("\(title)，\(count) 条")
    }

    /// Stored color, or by creation order for an idea without one (`ideas` is newest first).
    private func color(of idea: Idea) -> GoalColor {
        let index = ideas.firstIndex { $0.id == idea.id }.map { ideas.count - 1 - $0 } ?? 0
        return GoalPalette.displayColor(stored: idea.colorRaw, creationIndex: index)
    }

    private func open(_ idea: Idea) {
        // Drop the keyboard first, or UIKit hands it back to the composer when the sheet closes.
        composerFocused = false
        selectedIdea = idea
    }

    private func perform(_ action: IdeaAction, on idea: Idea) {
        let shownIDs = (segment == .pending ? IdeaRules.pending(ideas) : IdeaRules.organized(ideas)).map(\.id)
        focusAfterToast = (idea.id, IdeaRules.neighbor(of: idea.id, in: shownIDs))
        switch action {
        case .keep: feedback.keep(idea)
        case .restore: feedback.restore(idea)
        case .delete: feedback.delete(idea)
        case .convert: feedback.convert(idea, in: context)
        }
    }

    /// The toast takes VoiceOver focus while it shows. Afterwards focus returns to the note if
    /// it is still on this page (the action was undone), else its neighbor, else the overview.
    private func moveFocusAfterToast() {
        guard let target = focusAfterToast else { return }
        focusAfterToast = nil
        let shownIDs = (segment == .pending ? IdeaRules.pending(ideas) : IdeaRules.organized(ideas)).map(\.id)
        if shownIDs.contains(target.acted) {
            focusedNote = target.acted
        } else if let neighbor = target.neighbor, shownIDs.contains(neighbor) {
            focusedNote = neighbor
        } else {
            overviewFocused = true
        }
    }

    private func record() {
        guard QuickAdd.title(from: text) != nil else { return }
        var added: Idea?
        withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .spring(duration: 0.45, bounce: 0.3)) {
            // A new idea is pending, so show the page it lands on.
            segment = .pending
            added = IdeaStore.add(text, in: context)
        }
        guard let idea = added else { return }
        let sent = text
        text = ""
        // After a tap on the send button the keyboard can write the sent text back into the
        // focused field (Return does not hit this), so clear once more on the next run loop.
        Task { @MainActor in if text == sent { text = "" } }
        recordedCount += 1
        let announcement = IdeaRules.recordedAnnouncement(idea.text)
        Task { @MainActor in
            // Let VoiceOver finish reading the cleared field first, or it drops the message.
            try? await Task.sleep(for: .milliseconds(100))
            var message = AttributedString(announcement)
            message.accessibilitySpeechAnnouncementPriority = .high
            AccessibilityNotification.Announcement(message).post()
        }
    }

    /// From the tab bar with VoiceOver, Switch Control or an accessibility text size, only
    /// accessibility focus moves: the keyboard would cover the tab bar and most of the page.
    private func focusComposer(from source: IdeasComposerRequest.Source) async {
        // Setting focus during the tab switch animation often does not raise the keyboard.
        try? await Task.sleep(for: .milliseconds(350))
        let assisted = UIAccessibility.isVoiceOverRunning || UIAccessibility.isSwitchControlRunning
            || typeSize.isAccessibilitySize
        if source == .tabBar && assisted {
            try? await Task.sleep(for: .milliseconds(150))
            composerAccessibilityFocused = true
        } else {
            composerFocused = true
        }
    }
}

/// The note's VoiceOver actions: the same as its action sheet.
private struct IdeaNoteActions: ViewModifier {
    let idea: Idea
    let perform: (IdeaAction) -> Void

    func body(content: Content) -> some View {
        let actions = IdeaRules.actions(for: idea.status)
        content
            .accessibilityActions {
                if actions.contains(.convert) { Button("转入收集箱") { perform(.convert) } }
                if actions.contains(.keep) { Button("留着") { perform(.keep) } }
                if actions.contains(.restore) { Button("改回待整理") { perform(.restore) } }
                Button("删除") { perform(.delete) }
            }
    }
}

/// One triage round's fixed queue, the item that presents triage mode.
private struct TriageRound: Identifiable {
    let id = UUID()
    let ideas: [Idea]
}
