import QingCore
import SwiftData
import SwiftUI

/// The Ideas tab: write a passing thought down in one go, sort it out later
/// (docs/spec-ideas.md, ideas EXPERIENCE.md).
struct IdeasTab: View {
    @Environment(\.modelContext) private var context
    @Environment(\.ideasComposerRequest) private var composerRequest
    @Environment(\.dynamicTypeSize) private var typeSize

    @Query(filter: #Predicate<Idea> { $0.deletedAt == nil }, sort: \Idea.createdAt, order: .reverse)
    private var ideas: [Idea]

    @State private var text = ""
    @State private var handledRequest = 0
    @State private var recordedCount = 0
    @FocusState private var composerFocused: Bool
    @AccessibilityFocusState private var composerAccessibilityFocused: Bool

    var body: some View {
        NavigationStack {
            TimelineView(.everyMinute) { timeline in
                ScrollView {
                    // ponytail: plain list of pending ideas until the sticky-note wall (slice 46).
                    VStack(spacing: 10) {
                        if ideas.isEmpty {
                            Text("想到什么就写下来，不用想清楚，回头再整理。")
                                .font(.subheadline)
                                .foregroundStyle(Color.goalInkSecondary)
                                .multilineTextAlignment(.center)
                                .padding(.top, 120)
                                .accessibilityIdentifier("ideasEmpty")
                        }
                        ForEach(IdeaRules.pending(ideas)) { idea in
                            row(idea, now: timeline.date)
                        }
                    }
                    .padding(.horizontal, 13)
                    .padding(.vertical, 8)
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Color.goalPage.ignoresSafeArea())
            .navigationTitle("闪念")
            .navigationBarTitleDisplayMode(.inline)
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
            await focusComposer(from: composerRequest.source)
        }
    }

    private func row(_ idea: Idea, now: Date) -> some View {
        let time = IdeaRules.relativeTime(idea.createdAt, now: now)
        return VStack(alignment: .leading, spacing: 8) {
            Text(idea.text)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(Color.goalInk)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text(time)
                .font(.caption.monospacedDigit())
                .fontDesign(.rounded)
                .foregroundStyle(Color.goalInkSecondary)
        }
        .padding(13)
        .background(
            Color.goal(GoalPalette.displayColor(stored: idea.colorRaw, creationIndex: 0)),
            in: RoundedRectangle(cornerRadius: 22, style: .continuous)
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(idea.text)
        .accessibilityValue(time)
        .accessibilityIdentifier("ideaNote")
    }

    private func record() {
        guard let idea = IdeaStore.add(text, in: context) else { return }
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
