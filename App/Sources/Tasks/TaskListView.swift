import QingCore
import SwiftData
import SwiftUI

struct TaskListView: View {
    @Environment(\.modelContext) private var context
    let list: TaskList

    @State private var isQuickAddPresented = false
    @State private var toast: UndoToast?
    @State private var lastCompleted: TaskItem?
    /// Tasks just checked off, kept visible briefly so the completion animation can play.
    @State private var fadingIDs: Set<UUID> = []
    @State private var detailTask: TaskItem?
    /// Task whose "set date" swipe action is showing the preset dialog.
    @State private var dateTarget: TaskItem?

    /// Open tasks plus ones still playing their completion animation.
    private var openSection: [TaskItem] {
        (list.tasks ?? [])
            .filter { $0.deletedAt == nil && ($0.status == .open || fadingIDs.contains($0.id)) }
            .sorted { $0.sortOrder < $1.sortOrder }
    }

    private var completedSection: [TaskItem] {
        TaskQueries.completedTasks(list.tasks ?? []).filter { !fadingIDs.contains($0.id) }
    }

    var body: some View {
        let open = openSection
        let completed = completedSection
        let openCount = TaskQueries.openCount(list.tasks ?? [])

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
                        TaskRow(task: task, onToggle: { complete(task) }, onOpen: { detailTask = task })
                            .swipeActions(edge: .trailing) {
                                Button("删除", systemImage: "trash", role: .destructive) { trash(task) }
                                Button("放弃", systemImage: "xmark.circle") { markWontDo(task) }
                                    .tint(.gray)
                            }
                            .swipeActions(edge: .leading) {
                                Button("设置日期", systemImage: "calendar") { dateTarget = task }
                                    .tint(.accentColor)
                            }
                    }
                    if !completed.isEmpty {
                        Section {
                            if !list.completedCollapsed {
                                ForEach(completed) { task in
                                    TaskRow(task: task, onToggle: { reopen(task) }, onOpen: { detailTask = task })
                                        .swipeActions(edge: .trailing) {
                                            Button("删除", systemImage: "trash", role: .destructive) { trash(task) }
                                        }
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
                if openCount > 0 {
                    Text("\(openCount)")
                        .font(.subheadline.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .accessibilityLabel("\(openCount) 个未完成")
                        .accessibilityIdentifier("openCount")
                }
            }
        }
        .overlay(alignment: .bottomTrailing) {
            AddButton { isQuickAddPresented = true }
                .padding(20)
        }
        .overlay(alignment: .bottom) {
            if let toast {
                ToastView(message: toast.message, actionTitle: "撤销") { undoCompletion() }
                    .padding(.bottom, 96)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .task(id: toast.id) { await dismissWhenExpired(toast) }
            }
        }
        .sheet(isPresented: $isQuickAddPresented) {
            QuickAddSheet { title in
                TaskStore.addTask(titled: title, to: list, in: context)
            }
        }
        .navigationDestination(item: $detailTask) { task in
            TaskDetailView(task: task)
        }
        .confirmationDialog(
            "设置截止日期",
            isPresented: Binding(get: { dateTarget != nil }, set: { if !$0 { dateTarget = nil } }),
            titleVisibility: .visible
        ) {
            ForEach(QuickDate.allCases, id: \.self) { preset in
                Button(preset.title) {
                    dateTarget?.dueDate = preset.date(relativeTo: .now)
                    dateTarget = nil
                }
            }
        }
    }

    private func trash(_ task: TaskItem) {
        withAnimation { task.trash(at: .now) }
    }

    private func markWontDo(_ task: TaskItem) {
        withAnimation { task.markWontDo() }
    }

    private func complete(_ task: TaskItem) {
        let id = task.id
        fadingIDs.insert(id)
        task.complete(at: .now)
        lastCompleted = task
        withAnimation { toast = UndoToast(message: "已完成", now: .now) }
        Task {
            try? await Task.sleep(for: .milliseconds(300))
            _ = withAnimation(.easeOut(duration: 0.25)) { fadingIDs.remove(id) }
        }
    }

    private func reopen(_ task: TaskItem) {
        withAnimation { task.reopen() }
    }

    private func undoCompletion() {
        lastCompleted?.reopen()
        lastCompleted = nil
        withAnimation { toast = nil }
    }

    private func dismissWhenExpired(_ shown: UndoToast) async {
        let remaining = shown.expiresAt.timeIntervalSinceNow
        try? await Task.sleep(for: .seconds(max(remaining, 0)))
        guard !Task.isCancelled, toast?.id == shown.id else { return }
        withAnimation { toast = nil }
        lastCompleted = nil
    }
}

private struct TaskRow: View {
    let task: TaskItem
    /// Called on checkbox tap: completes an open task or reopens a completed one.
    let onToggle: () -> Void
    /// Called on tapping the rest of the row: opens the task detail.
    let onOpen: () -> Void

    var body: some View {
        let done = task.status == .completed
        HStack(spacing: 12) {
            Button(action: onToggle) {
                Image(systemName: done ? "checkmark.square.fill" : "square")
                    .font(.title3)
                    .foregroundStyle(done ? Color.accentColor : priorityColor)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(done ? "标记为未完成" : "标记为完成")

            Button(action: onOpen) {
                HStack {
                    Text(task.title)
                        .strikethrough(done)
                        .foregroundStyle(done ? .secondary : .primary)
                        .accessibilityIdentifier(done ? "completedTaskRow" : "taskRow")
                    Spacer(minLength: 0)
                    if let due = task.dueDate {
                        Text(due, format: .dateTime.month().day())
                            .font(.footnote)
                            .foregroundStyle(!done && due < Calendar.current.startOfDay(for: .now) ? .red : .secondary)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint("打开任务详情")
        }
        .padding(.vertical, 4)
    }

    private var priorityColor: Color {
        switch task.priority {
        case .none: .secondary
        case .low: .blue
        case .medium: .orange
        case .high: .red
        }
    }
}

extension QuickDate {
    var title: String {
        switch self {
        case .today: "今天"
        case .tomorrow: "明天"
        case .nextMonday: "下周一"
        case .none: "清除日期"
        }
    }
}

extension TaskPriority {
    var title: String {
        switch self {
        case .none: "无"
        case .low: "低"
        case .medium: "中"
        case .high: "高"
        }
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

private struct AddButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "plus")
                .font(.title2.weight(.semibold))
                .foregroundStyle(.white)
                .frame(width: 56, height: 56)
                .background(Circle().fill(Color.accentColor))
                .shadow(color: .black.opacity(0.15), radius: 8, y: 4)
        }
        .accessibilityLabel("添加任务")
        .accessibilityIdentifier("addTask")
    }
}

private struct ToastView: View {
    let message: String
    let actionTitle: String
    let action: () -> Void

    var body: some View {
        HStack(spacing: 16) {
            Text(message)
            Button(actionTitle, action: action)
                .fontWeight(.semibold)
                .accessibilityIdentifier("undo")
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .foregroundStyle(.white)
        .background(Capsule().fill(Color.black.opacity(0.85)))
    }
}

/// Bottom sheet for adding tasks in a row; stays open after each submit.
struct QuickAddSheet: View {
    @Environment(\.dismiss) private var dismiss
    let onSubmit: (String) -> Void

    @State private var text = ""
    @FocusState private var focused: Bool

    var body: some View {
        HStack(spacing: 12) {
            TextField("准备做什么？", text: $text)
                .focused($focused)
                .submitLabel(.done)
                .onSubmit(submit)
                .accessibilityIdentifier("quickAddField")
            Button("添加", action: submit)
                .disabled(QuickAdd.title(from: text) == nil)
        }
        .padding()
        .presentationDetents([.height(80)])
        .onAppear { focused = true }
    }

    private func submit() {
        guard QuickAdd.title(from: text) != nil else {
            dismiss()
            return
        }
        onSubmit(text)
        text = ""
        focused = true
    }
}
