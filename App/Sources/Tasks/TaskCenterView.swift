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

    var body: some View {
        let groups = frozenGroups ?? liveGroups
        let completed = groups.completedToday.filter { !feedback.fadingIDs.contains($0.id) }

        Group {
                List {
                    OverviewCardRow(card: .taskCenter(tasks, now: now), page: .taskCenter)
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
                                        .taskCard(priority: task.priority, isDone: true, taskID: task.id)
                                    } else {
                                        TaskRow(
                                            task: task,
                                            onToggle: { withAnimation { task.reopen() } },
                                            onOpen: { open(task) },
                                            isCompact: true
                                        )
                                        .taskSwipeActions(task) { dateTarget = task }
                                        .taskCard(priority: task.priority, isDone: true, taskID: task.id)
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
