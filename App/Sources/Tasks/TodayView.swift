import QingCore
import SwiftData
import SwiftUI

/// The Today smart list: overdue tasks pinned on top, then today's tasks, from every list (ADR 0004).
struct TodayView: View {
    @Environment(\.modelContext) private var context
    @Query(filter: #Predicate<TaskItem> { $0.deletedAt == nil })
    private var tasks: [TaskItem]

    /// Reference time, refreshed by the parent when the day may have changed.
    let now: Date
    /// Where tasks added from Today are stored.
    let inbox: TaskList?

    @State private var feedback = CompletionFeedback()
    @State private var isQuickAddPresented = false
    @State private var detailTask: TaskItem?
    @State private var dateTarget: TaskItem?
    @FocusState private var subtaskFocus: UUID?

    var body: some View {
        // Keep just-completed tasks visible while their animation plays.
        let groups = TodayQuery.groups(tasks, now: now) {
            $0.isActiveOpen || feedback.fadingIDs.contains($0.id)
        }

        Group {
            if groups.isEmpty {
                ContentUnavailableView(
                    "今天没有待办",
                    systemImage: "sun.max",
                    description: Text("轻点 + 添加今天的任务")
                )
            } else {
                List {
                    if !groups.overdue.isEmpty {
                        Section {
                            rows(groups.overdue)
                        } header: {
                            Text("已逾期").foregroundStyle(.red)
                        }
                    }
                    if !groups.today.isEmpty {
                        Section("今天") {
                            rows(groups.today)
                        }
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
                .pageBackground()
            }
        }
        .navigationTitle("今天")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                CountBadge(count: TodayQuery.groups(tasks, now: now).count)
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
        .quickDateDialog(for: $dateTarget)
    }

    private func rows(_ tasks: [TaskItem]) -> some View {
        ForEach(tasks) { task in
            ExpandableTaskRows(
                task: task,
                listName: task.list?.name,
                feedback: feedback,
                focus: $subtaskFocus,
                onOpen: { detailTask = task },
                onSetDate: { dateTarget = task }
            )
        }
    }
}
