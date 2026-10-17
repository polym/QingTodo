import QingCore
import SwiftData
import SwiftUI

/// A stored list (Inbox or user list): open tasks, then a collapsible "Completed" group.
struct TaskListView: View {
    @Environment(\.modelContext) private var context
    let list: TaskList

    @State private var feedback = CompletionFeedback()
    @State private var isQuickAddPresented = false
    @State private var detailTask: TaskItem?
    /// Task whose "set date" swipe action is showing the preset dialog.
    @State private var dateTarget: TaskItem?

    /// Open tasks plus ones still playing their completion animation.
    private var openSection: [TaskItem] {
        (list.tasks ?? [])
            .filter { $0.deletedAt == nil && ($0.status == .open || feedback.fadingIDs.contains($0.id)) }
            .sorted { $0.sortOrder < $1.sortOrder }
    }

    private var completedSection: [TaskItem] {
        TaskQueries.completedTasks(list.tasks ?? []).filter { !feedback.fadingIDs.contains($0.id) }
    }

    var body: some View {
        let open = openSection
        let completed = completedSection

        Group {
            if open.isEmpty && completed.isEmpty {
                ContentUnavailableView(
                    "没有待办",
                    systemImage: "checkmark.circle",
                    description: Text("轻点 + 添加任务")
                )
            } else {
                List {
                    ForEach(open) { task in
                        TaskRow(task: task, onToggle: { feedback.complete(task) }, onOpen: { detailTask = task })
                            .taskSwipeActions(task) { dateTarget = task }
                    }
                    if !completed.isEmpty {
                        Section {
                            if !list.completedCollapsed {
                                ForEach(completed) { task in
                                    TaskRow(task: task, onToggle: { reopen(task) }, onOpen: { detailTask = task })
                                        .taskSwipeActions(task) { dateTarget = task }
                                }
                            }
                        } header: {
                            CompletedHeader(count: completed.count, isCollapsed: list.completedCollapsed) {
                                withAnimation { list.completedCollapsed.toggle() }
                            }
                        }
                    }
                }
                .listStyle(.plain)
            }
        }
        .navigationTitle(list.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                CountBadge(count: TaskQueries.openCount(list.tasks ?? []))
            }
        }
        .overlay(alignment: .bottomTrailing) {
            AddButton { isQuickAddPresented = true }
                .padding(20)
        }
        .modifier(UndoToastOverlay(feedback: feedback))
        .sheet(isPresented: $isQuickAddPresented) {
            QuickAddSheet { title in
                TaskStore.addTask(titled: title, to: list, in: context)
            }
        }
        .navigationDestination(item: $detailTask) { task in
            TaskDetailView(task: task)
        }
        .quickDateDialog(for: $dateTarget)
    }

    private func reopen(_ task: TaskItem) {
        withAnimation { task.reopen() }
    }
}

private struct CompletedHeader: View {
    let count: Int
    let isCollapsed: Bool
    let onToggle: () -> Void

    var body: some View {
        Button(action: onToggle) {
            HStack {
                Text("已完成 \(count)")
                Spacer()
                Image(systemName: "chevron.right")
                    .rotationEffect(.degrees(isCollapsed ? 0 : 90))
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("已完成，\(count) 个")
        .accessibilityValue(isCollapsed ? "已折叠" : "已展开")
        .accessibilityIdentifier("completedHeader")
    }
}
