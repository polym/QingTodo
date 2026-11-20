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
    @FocusState private var composerFocused: Bool
    @AccessibilityFocusState private var composerAccessibilityFocused: Bool

    var body: some View {
        NavigationStack {
            TimelineView(.everyMinute) { timeline in
                ScrollView { page(now: timeline.date) }
            }
            .scrollDismissesKeyboard(.interactively)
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
            .safeAreaInset(edge: .bottom) {
                IdeaComposer(
                    text: $text,
                    focused: $composerFocused,
                    accessibilityFocused: $composerAccessibilityFocused,
                    onSubmit: record
                )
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
                IdeasOverview(todayCount: IdeaRules.todayCount(ideas, now: now), pendingCount: pending.count)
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

    private func record() {
        guard QuickAdd.title(from: text) != nil else { return }
        var added: Idea?
        withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .spring(duration: 0.45, bounce: 0.3)) {
            // A new idea is pending, so show the page it lands on.
            segment = .pending
            added = IdeaStore.add(text, in: context)
        }
        guard let idea = added else { return }
        text = ""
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
