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
    /// Task whose inline "add subtask" field has focus.
    @FocusState private var subtaskFocus: UUID?

    @State private var isEditingList = false
    @State private var isConfirmingDelete = false

    /// Open tasks plus ones still playing their completion animation, in the list's sort mode.
    private var openSection: [TaskItem] {
        list.sortMode.sorted(
            (list.tasks ?? [])
                .filter { $0.deletedAt == nil && ($0.status == .open || feedback.fadingIDs.contains($0.id)) }
        )
    }

    private var completedSection: [TaskItem] {
        guard !list.hideCompleted else { return [] }
        return TaskQueries.completedTasks(list.tasks ?? []).filter { !feedback.fadingIDs.contains($0.id) }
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
                        ExpandableTaskRows(
                            task: task,
                            feedback: feedback,
                            focus: $subtaskFocus,
                            onOpen: { detailTask = task },
                            onSetDate: { dateTarget = task }
                        )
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
                .scrollContentBackground(.hidden)
                .pageBackground()
            }
        }
        .navigationTitle(list.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                CountBadge(count: TaskQueries.openCount(list.tasks ?? []))
            }
            ToolbarItem(placement: .topBarTrailing) {
                moreMenu
            }
        }
        .sheet(isPresented: $isEditingList) {
            ListEditorSheet(target: .edit(list)) { name, icon in
                TaskStore.updateList(list, name: name, icon: icon)
            }
        }
        .confirmationDialog("删除清单“\(list.name)”？", isPresented: $isConfirmingDelete, titleVisibility: .visible) {
            Button("删除", role: .destructive) { TaskStore.deleteList(list) }
        } message: {
            Text("清单和其中的任务会移到垃圾桶，30 天内可以恢复。")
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

    /// Sort mode, completed visibility, and edit/delete for user lists.
    private var moreMenu: some View {
        Menu {
            Picker("排序方式", selection: Binding(get: { list.sortMode }, set: { mode in
                withAnimation { list.sortMode = mode }
            })) {
                ForEach(TaskSort.allCases, id: \.self) { Text($0.title).tag($0) }
            }
            .pickerStyle(.menu)

            Button(
                list.hideCompleted ? "显示已完成" : "隐藏已完成",
                systemImage: list.hideCompleted ? "eye" : "eye.slash"
            ) {
                withAnimation { list.hideCompleted.toggle() }
            }

            if ListRules.isEditable(list.kind) {
                Divider()
                Button("编辑清单", systemImage: "pencil") { isEditingList = true }
                Button("删除清单", systemImage: "trash", role: .destructive) { isConfirmingDelete = true }
            }
        } label: {
            Image(systemName: "ellipsis.circle")
        }
        .accessibilityLabel("更多")
        .accessibilityIdentifier("listMore")
    }
}

extension TaskSort {
    var title: String {
        switch self {
        case .manual: "自定义"
        case .dueDate: "按截止日期"
        case .priority: "按优先级"
        case .title: "按标题"
        }
    }
}

struct CompletedHeader: View {
    var title = "已完成"
    let count: Int
    let isCollapsed: Bool
    let onToggle: () -> Void

    var body: some View {
        Button(action: onToggle) {
            HStack {
                Text("\(title) \(count)")
                Spacer()
                Image(systemName: "chevron.right")
                    .rotationEffect(.degrees(isCollapsed ? 0 : 90))
            }
            .font(.subheadline)
            .foregroundStyle(Color.textSecondary)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(title)，\(count) 个")
        .accessibilityValue(isCollapsed ? "已折叠" : "已展开")
        .accessibilityIdentifier("completedHeader")
    }
}
