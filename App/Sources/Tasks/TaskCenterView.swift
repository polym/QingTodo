import QingCore
import SwiftData
import SwiftUI

/// The task center, default page of the Tasks tab: today (overdue first, with a soft badge),
/// tomorrow, and everything completed today, from every list (ADR 0004).
struct TaskCenterView: View {
    @Environment(\.modelContext) private var context
    @Query(filter: #Predicate<TaskItem> { $0.deletedAt == nil })
    private var tasks: [TaskItem]

    /// Reference time, refreshed by the parent when the day may have changed.
    let now: Date
    /// Where tasks added from the task center are stored.
    let inbox: TaskList?

    @AppStorage("taskCenterCompletedCollapsed") private var completedCollapsed = true
    @State private var feedback = CompletionFeedback()
    @Environment(EditPanelPresenter.self) private var editPanel
    /// The groups as they were when the edit panel opened; cards stay put while editing.
    @State private var frozenGroups: TaskCenterGroups<TaskItem>?
    @State private var detailGoal: TaskItem?
    @State private var dateTarget: TaskItem?
    @FocusState private var subtaskFocus: UUID?
    @State private var composerExpanded = false
    /// Day of the last "今天的事都做完了", so it shows at most once a day.
    @AppStorage("allDoneShownAt") private var allDoneShownAt: Double = 0
    /// Set when the last task of today is completed; shown once its toast is gone.
    @State private var allDonePending = false
    @State private var showsAllDone = false

    /// Open tasks due today or overdue, and tasks completed today (not generated ones).
    private var todayCounts: TodayCounts {
        let groups = TodayQuery.taskCenter(tasks, now: now)
        return TodayCounts(remaining: groups.today.count, done: groups.completedToday.filter { !$0.isGenerated }.count)
    }

    var body: some View {
        let groups = frozenGroups ?? liveGroups
        let completed = groups.completedToday.filter { !feedback.fadingIDs.contains($0.id) }

        Group {
                List {
                    OverviewCardRow(card: .taskCenter(tasks, now: now))
                    if groups.today.isEmpty && groups.tomorrow.isEmpty && completed.isEmpty {
                        EmptyIllustration(emoji: "🌤️", text: "今天很空，\n在下方写下第一件事吧")
                    }
                    if !groups.today.isEmpty {
                        Section {
                            rows(groups.today, groups: groups)
                        } header: {
                            SectionLabel(text: "今天 · \(groups.today.count)")
                        }
                    }
                    if !groups.tomorrow.isEmpty {
                        Section {
                            rows(groups.tomorrow, groups: groups)
                        } header: {
                            SectionLabel(text: "明天 · \(groups.tomorrow.count)")
                        }
                    }
                    if !completed.isEmpty {
                        Section {
                            if !completedCollapsed {
                                ForEach(completed) { task in
                                    if task.isGenerated {
                                        TaskRow(
                                            task: task,
                                            onToggle: { feedback.undoGenerated(task, in: context) },
                                            onOpen: { openGoal(of: task) },
                                            isCompact: true
                                        )
                                        .generatedTaskSwipeActions(task, feedback: feedback, context: context)
                                        .taskCard(taskID: task.id)
                                    } else {
                                        TaskRow(
                                            task: task,
                                            onToggle: { withAnimation { task.reopen() } },
                                            onOpen: { open(task) },
                                            isCompact: true
                                        )
                                        .taskSwipeActions(task) { dateTarget = task }
                                        .taskCard(taskID: task.id)
                                    }
                                }
                            }
                        } header: {
                            CompletedHeader(title: "今天已完成", count: completed.count, isCollapsed: completedCollapsed) {
                                withAnimation { completedCollapsed.toggle() }
                            }
                        }
                    }
                }
                .listStyle(.plain)
                .dismissesComposer(when: composerExpanded) { composerExpanded = false }
                .scrollContentBackground(.hidden)
                .followsSubtaskAdds()
                .pageBackground()
        }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 0) {
                ToastSlot(feedback: feedback)
                ComposerBar(page: .taskCenter, now: now, isExpanded: $composerExpanded) { text, due, priority in
                    guard let inbox else { return }
                    feedback.add(text, due: due, priority: priority, to: inbox, from: .taskCenter, now: now, in: context)
                }
            }
        }
        .scrollDisabled(editPanel.isOpen)
        .onChange(of: todayCounts) { before, after in
            if after.remaining > 0 { allDonePending = false }
            // ponytail: off in UI tests, where it would cover the next step; QingCore tests cover the rule.
            guard !ProcessInfo.processInfo.arguments.contains("-uiTesting") else { return }
            // Only a completion counts, not deleting or postponing the last task.
            guard after.done > before.done else { return }
            let last = allDoneShownAt > 0 ? Date(timeIntervalSince1970: allDoneShownAt) : nil
            if AllDoneCelebration.shouldShow(remainingBefore: before.remaining, remainingAfter: after.remaining, lastShown: last, now: .now) {
                allDonePending = true
            }
        }
        .onChange(of: feedback.toast == nil) { _, toastGone in
            // Undo stays reachable first; the celebration waits for the toast to go.
            guard toastGone && allDonePending else { return }
            allDonePending = false
            guard todayCounts.remaining == 0 else { return }
            allDoneShownAt = Date.now.timeIntervalSince1970
            showsAllDone = true
        }
        .modifier(AllDoneOverlay(isShown: $showsAllDone, done: todayCounts.done))
        .onChange(of: editPanel.task?.id) { _, id in
            if id == nil { withAnimation { frozenGroups = nil } }
        }
        .navigationDestination(item: $detailGoal) { goal in
            GoalDetailView(goal: goal) { feedback.delete(goal: $0, in: context) }
        }
        .quickDateDialog(for: $dateTarget) { task in
            if let hint = LeaveHint.message(page: .taskCenter, newDueDate: task.dueDate, now: now) {
                feedback.showHint(hint)
            }
        }
    }

    private func rows(_ tasks: [TaskItem], groups: TaskCenterGroups<TaskItem>) -> some View {
        ForEach(tasks) { task in
            ExpandableTaskRows(
                task: task,
                isCompact: true,
                isOverdue: groups.isOverdue(task),
                feedback: feedback,
                focus: $subtaskFocus,
                onOpen: { open(task) },
                onSetDate: { dateTarget = task }
            )
        }
    }

    // Keep just-completed tasks in their open group while their animation plays.
    private var liveGroups: TaskCenterGroups<TaskItem> {
        TodayQuery.taskCenter(tasks, now: now) {
            $0.isActiveOpen || feedback.fadingIDs.contains($0.id)
        }
    }

    private func open(_ task: TaskItem) {
        frozenGroups = liveGroups
        editPanel.open(task, from: .taskCenter, feedback: feedback)
    }

    /// Generated tasks are read-only: they open the goal they came from.
    private func openGoal(of task: TaskItem) {
        if let goal = TaskStore.sourceGoal(of: task) {
            detailGoal = goal
        }
    }
}

/// Group title in the task center, e.g. "今天 · 4".
private struct SectionLabel: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.footnote.bold())
            .foregroundStyle(.primary)
            .textCase(nil)
            .accessibilityAddTraits(.isHeader)
    }
}

/// A small illustration and one line under an empty page's overview block (palette EXPERIENCE.md).
struct EmptyIllustration: View {
    let emoji: String
    let text: String

    var body: some View {
        VStack(spacing: 14) {
            Text(emoji)
                .font(.system(size: 44))
                .frame(width: 90, height: 90)
                .background(Color.accentSoft, in: Circle())
                .accessibilityHidden(true)
            Text(text)
                .font(.subheadline)
                .foregroundStyle(Color.goalInkSecondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 48)
        .listRowBackground(Color.clear)
        .listRowSeparator(.hidden)
    }
}

/// "今天的事都做完了": an illustration, how many were done and "好耶", over falling confetti.
/// Modal for VoiceOver; tapping outside, escape or the button closes it.
private struct AllDoneOverlay: ViewModifier {
    @Binding var isShown: Bool
    let done: Int

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AccessibilityFocusState private var titleFocused: Bool

    func body(content: Content) -> some View {
        content.overlay {
            if isShown {
                ZStack {
                    Color.scrim.opacity(0.3)
                        .ignoresSafeArea()
                        .onTapGesture { isShown = false }
                        .accessibilityHidden(true)
                    if !reduceMotion { Confetti().ignoresSafeArea().allowsHitTesting(false) }
                    card
                        .padding(.horizontal, 24)
                        .transition(reduceMotion ? .opacity : .scale(scale: 0.85).combined(with: .opacity))
                }
                .transition(.opacity)
                .sensoryFeedback(.success, trigger: isShown)
            }
        }
        .animation(reduceMotion ? .easeOut(duration: 0.2) : .spring(response: 0.3, dampingFraction: 0.8), value: isShown)
    }

    private var card: some View {
        VStack(spacing: 8) {
            Text("🎉")
                .font(.system(size: 56))
                .frame(width: 120, height: 120)
                .background(Color.accentSoft, in: Circle())
                .accessibilityHidden(true)
            Text("今天的事都做完了")
                .font(.title2.weight(.black))
                .accessibilityAddTraits(.isHeader)
                .accessibilityFocused($titleFocused)
            Text("已完成 \(done) 件")
                .font(.subheadline)
                .foregroundStyle(Color.goalInkSecondary)
                .padding(.bottom, 8)
            Button { isShown = false } label: {
                Text("好耶").frame(maxWidth: .infinity)
            }
            .buttonStyle(.paperAction)
            .accessibilityIdentifier("allDoneClose")
        }
        .foregroundStyle(Color.goalInk)
        .padding(24)
        .frame(maxWidth: 360)
        .paperCard(cornerRadius: 30)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape) { isShown = false }
        .accessibilityIdentifier("allDoneCelebration")
        .onAppear { titleFocused = true }
    }
}

private struct TodayCounts: Equatable {
    let remaining: Int
    let done: Int
}
