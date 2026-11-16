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
    @State private var isQuickAddPresented = false
    @State private var detailTask: TaskItem?
    @State private var detailGoal: TaskItem?
    @State private var dateTarget: TaskItem?
    @FocusState private var subtaskFocus: UUID?

    var body: some View {
        // Keep just-completed tasks in their open group while their animation plays.
        let groups = TodayQuery.taskCenter(tasks, now: now) {
            $0.isActiveOpen || feedback.fadingIDs.contains($0.id)
        }
        let completed = groups.completedToday.filter { !feedback.fadingIDs.contains($0.id) }

        Group {
            if groups.today.isEmpty && groups.tomorrow.isEmpty && completed.isEmpty {
                ContentUnavailableView(
                    "今天和明天都没有安排",
                    systemImage: "sun.max",
                    description: Text("轻点 + 添加今天的任务")
                )
            } else {
                List {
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
                                        .taskCard(priority: task.priority, isDone: true)
                                    } else {
                                        TaskRow(
                                            task: task,
                                            onToggle: { withAnimation { task.reopen() } },
                                            onOpen: { detailTask = task },
                                            isCompact: true
                                        )
                                        .taskSwipeActions(task) { dateTarget = task }
                                        .taskCard(priority: task.priority, isDone: true)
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
                .scrollContentBackground(.hidden)
                .pageBackground()
            }
        }
        .overlay(alignment: .bottomTrailing) {
            AddButton { isQuickAddPresented = true }
                .padding(20)
        }
        .modifier(UndoToastOverlay(feedback: feedback))
        .sheet(isPresented: $isQuickAddPresented) {
            QuickAddSheet { title in
                guard let inbox else { return }
                TaskStore.addTask(titled: title, to: inbox, in: context, dueDate: Calendar.current.startOfDay(for: now))
            }
        }
        .navigationDestination(item: $detailTask) { task in
            TaskDetailView(task: task)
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
                onOpen: { detailTask = task },
                onSetDate: { dateTarget = task }
            )
        }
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
