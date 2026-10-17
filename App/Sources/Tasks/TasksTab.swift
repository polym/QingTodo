import QingCore
import SwiftData
import SwiftUI

/// The Tasks tab. Shows the Inbox until the drawer (slice 02) adds list switching.
struct TasksTab: View {
    @Query(filter: #Predicate<TaskList> { $0.kindRaw == "inbox" && $0.deletedAt == nil })
    private var inboxes: [TaskList]

    var body: some View {
        NavigationStack {
            if let inbox = inboxes.first {
                TaskListView(list: inbox)
            } else {
                ProgressView()
            }
        }
    }
}

struct TaskListView: View {
    @Environment(\.modelContext) private var context
    let list: TaskList

    @State private var isQuickAddPresented = false
    @State private var toast: UndoToast?
    @State private var lastCompleted: TaskItem?
    /// Tasks just checked off, kept visible briefly so the completion animation can play.
    @State private var fadingIDs: Set<UUID> = []

    private var visibleTasks: [TaskItem] {
        (list.tasks ?? [])
            .filter { $0.deletedAt == nil && ($0.status == .open || fadingIDs.contains($0.id)) }
            .sorted { $0.sortOrder < $1.sortOrder }
    }

    var body: some View {
        let tasks = visibleTasks
        let openCount = TaskQueries.openCount(list.tasks ?? [])

        Group {
            if tasks.isEmpty {
                ContentUnavailableView(
                    "没有待办",
                    systemImage: "checkmark.circle",
                    description: Text("轻点 + 添加任务")
                )
            } else {
                List(tasks) { task in
                    TaskRow(task: task) { complete(task) }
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
    let onComplete: () -> Void

    var body: some View {
        let done = task.status == .completed
        HStack(spacing: 12) {
            Button(action: onComplete) {
                Image(systemName: done ? "checkmark.square.fill" : "square")
                    .font(.title3)
                    .foregroundStyle(done ? Color.accentColor : .secondary)
            }
            .buttonStyle(.plain)
            .disabled(done)
            .accessibilityLabel(done ? "已完成" : "标记为完成")

            Text(task.title)
                .strikethrough(done)
                .foregroundStyle(done ? .secondary : .primary)
            Spacer(minLength: 0)
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("taskRow")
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
