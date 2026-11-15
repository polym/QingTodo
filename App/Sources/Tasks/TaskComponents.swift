import QingCore
import SwiftData
import SwiftUI
import UIKit

// Building blocks shared by list pages (user lists, Inbox, Today).

/// Completion animation and "done · undo" toast state for one task page.
@MainActor
@Observable
final class CompletionFeedback {
    /// Tasks just checked off, kept visible briefly so the completion animation can play.
    private(set) var fadingIDs: Set<UUID> = []
    private(set) var toast: UndoToast?
    /// Undo for the action behind the current toast. A newer toast replaces it.
    @ObservationIgnored private var pendingUndo: (() -> Void)?

    func complete(_ task: TaskItem) {
        let id = task.id
        fadingIDs.insert(id)
        task.complete(at: .now)
        show("已完成") { task.reopen() }
        Task {
            try? await Task.sleep(for: .milliseconds(300))
            _ = withAnimation(.easeOut(duration: 0.25)) { fadingIDs.remove(id) }
        }
    }

    func delete(_ subtask: Subtask) {
        withAnimation { subtask.softDelete(at: .now) }
        show("已删除") { subtask.restore() }
    }

    /// Unchecking or deleting a generated task undoes what made it (with undo): a check-in,
    /// or finishing a checklist goal, which goes back to in progress.
    func undoGenerated(_ task: TaskItem, in context: ModelContext) {
        if let checkIn = TaskStore.checkIn(generating: task) {
            undo(checkIn, in: context)
        } else if let goal = TaskStore.goal(completedBy: task) {
            reopen(goal, in: context)
        } else {
            withAnimation { task.reopen() }
        }
    }

    /// Finishes a goal; undo puts it back in progress.
    func complete(goal: TaskItem, in context: ModelContext) {
        withAnimation { try? TaskStore.completeGoal(goal, in: context) }
        show("目标已完成") { try? TaskStore.reopenGoal(goal, in: context) }
    }

    /// Deletes a goal; undo brings it back with its generated tasks linked again.
    func delete(goal: TaskItem, in context: ModelContext) {
        guard let links = try? TaskStore.deleteGoal(goal, in: context) else { return }
        show("已删除目标") { TaskStore.restoreGoal(goal, links: links) }
    }

    /// Puts a finished goal back in progress; undo finishes it again at its original
    /// completion time, so the task it generates goes back to the same day.
    func reopen(_ goal: TaskItem, in context: ModelContext) {
        let completedAt = goal.completedAt ?? .now
        withAnimation { try? TaskStore.reopenGoal(goal, in: context) }
        show("目标已恢复为进行中") { try? TaskStore.completeGoal(goal, at: completedAt, in: context) }
    }

    /// Marks a completed task as not done; undo restores its original completion time.
    func reopen(_ task: TaskItem) {
        guard task.status == .completed else { return }
        let completedAt = task.completedAt
        withAnimation { task.reopen() }
        show("已标记为未完成") {
            task.status = .completed
            task.completedAt = completedAt
        }
    }

    /// Deletes a check-in from the log together with its generated task (with undo).
    func undo(_ checkIn: GoalCheckIn, in context: ModelContext) {
        withAnimation { try? TaskStore.undoCheckIn(checkIn, in: context) }
        show("已撤销打卡") { try? TaskStore.restoreCheckIn(checkIn, in: context) }
    }

    /// Whether the current toast offers "undo"; leave hints do not.
    var canUndo: Bool { pendingUndo != nil }

    /// A message without undo, e.g. where a task went after its due date changed.
    /// Also read out by VoiceOver.
    func showHint(_ message: String) {
        pendingUndo = nil
        withAnimation { toast = UndoToast(message: message, now: .now, duration: UndoToast.hintDuration) }
        AccessibilityNotification.Announcement(message).post()
    }

    func undo() {
        withAnimation { pendingUndo?() }
        pendingUndo = nil
        withAnimation { toast = nil }
    }

    private func show(_ message: String, undo: @escaping () -> Void) {
        pendingUndo = undo
        withAnimation { toast = UndoToast(message: message, now: .now) }
        AccessibilityNotification.Announcement("\(message)，可撤销").post()
    }

    func dismissWhenExpired(_ shown: UndoToast) async {
        // Assistive tech users need longer than the default to reach the undo button.
        let assisted = UIAccessibility.isVoiceOverRunning || UIAccessibility.isSwitchControlRunning
        let remaining = assisted
            ? UndoToast.assistedDuration - (UndoToast.duration - shown.expiresAt.timeIntervalSinceNow)
            : shown.expiresAt.timeIntervalSinceNow
        try? await Task.sleep(for: .seconds(max(remaining, 0)))
        guard !Task.isCancelled, toast?.id == shown.id else { return }
        withAnimation { toast = nil }
        pendingUndo = nil
    }
}

struct UndoToastOverlay: ViewModifier {
    let feedback: CompletionFeedback

    func body(content: Content) -> some View {
        content.overlay(alignment: .bottom) {
            if let toast = feedback.toast {
                ToastView(message: toast.message, actionTitle: feedback.canUndo ? "撤销" : nil) { feedback.undo() }
                    .padding(.bottom, 96)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .task(id: toast.id) { await feedback.dismissWhenExpired(toast) }
            }
        }
    }
}

extension View {
    /// Trailing: delete, won't do. Leading: set date, and subtasks where the page can expand rows.
    /// Status-changing actions only for open tasks.
    func taskSwipeActions(
        _ task: TaskItem,
        onAddSubtask: (() -> Void)? = nil,
        onSetDate: @escaping () -> Void
    ) -> some View {
        self
            .swipeActions(edge: .trailing) {
                Button("删除", systemImage: "trash", role: .destructive) {
                    withAnimation { task.trash(at: .now) }
                }
                if task.status == .open {
                    Button("放弃", systemImage: "xmark.circle") {
                        withAnimation { task.markWontDo() }
                    }
                    .tint(.gray)
                }
            }
            .swipeActions(edge: .leading) {
                if task.status == .open {
                    Button("设置日期", systemImage: "calendar", action: onSetDate)
                        .tint(.accentColor)
                    if let onAddSubtask {
                        Button("子任务", systemImage: "checklist", action: onAddSubtask)
                            .tint(.indigo)
                    }
                }
            }
    }

    /// Generated tasks are read-only: the only swipe is delete, which undoes their source.
    func generatedTaskSwipeActions(_ task: TaskItem, feedback: CompletionFeedback, context: ModelContext) -> some View {
        swipeActions(edge: .trailing) {
            Button("删除", systemImage: "trash", role: .destructive) {
                feedback.undoGenerated(task, in: context)
            }
        }
    }

    /// Due-date presets for the "set date" swipe action. `onSet` runs after the date changed.
    func quickDateDialog(for target: Binding<TaskItem?>, onSet: @escaping (TaskItem) -> Void = { _ in }) -> some View {
        confirmationDialog(
            "设置截止日期",
            isPresented: Binding(get: { target.wrappedValue != nil }, set: { if !$0 { target.wrappedValue = nil } }),
            titleVisibility: .visible
        ) {
            ForEach(QuickDate.allCases, id: \.self) { preset in
                Button(preset.title) {
                    if let task = target.wrappedValue {
                        task.dueDate = preset.date(relativeTo: .now)
                        onSet(task)
                    }
                    target.wrappedValue = nil
                }
            }
        }
    }
}

struct TaskRow: View {
    let task: TaskItem
    /// Shown under the title on pages that mix lists, e.g. Today.
    var listName: String?
    /// Called on checkbox tap: completes an open task or reopens a completed one.
    let onToggle: () -> Void
    /// Called on tapping the rest of the row: opens the task detail.
    let onOpen: () -> Void
    /// Set on pages where open tasks can show their subtasks under the row.
    var onToggleExpanded: (() -> Void)?
    /// Task center style: no list name or date, only an "overdue" badge when `isOverdue`.
    var isCompact = false
    var isOverdue = false

    private var progress: SubtaskProgress { SubtaskRules.progress(task.subtasks ?? []) }
    /// Kept during the completion fade so the row's layout does not jump before it leaves.
    private var canExpand: Bool { onToggleExpanded != nil }
    /// An expanded row with no subtasks left must still be collapsible.
    private var showsChevron: Bool {
        SubtaskRules.isEditable(parent: task) && (progress.isShown || task.subtasksExpanded)
    }

    var body: some View {
        let done = task.status == .completed
        HStack(spacing: 12) {
            Button(action: onToggle) {
                Image(systemName: done ? "checkmark.square.fill" : "square")
                    .font(.title3)
                    .foregroundStyle(done ? Color.accentColor : priorityColor)
                    // Spec 8.6: 0.8 -> 1.1 -> 1 bounce on completion.
                    .symbolEffect(.bounce, value: done)
                    // Spec 9: 44pt hit area around the 20pt glyph.
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .sensoryFeedback(.impact(weight: .light), trigger: done) { _, isDone in isDone }
            .padding(.horizontal, -12)
            .accessibilityLabel(done ? "标记为未完成" : "标记为完成")

            Button(action: onOpen) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(task.title)
                            .strikethrough(done)
                            .foregroundStyle(done ? .secondary : .primary)
                        if let listName, !isCompact {
                            Text(listName)
                                .font(.caption)
                                .foregroundStyle(Color.textSecondary)
                        }
                    }
                    Spacer(minLength: 0)
                    if progress.isShown {
                        Label(progress.text, systemImage: "checklist")
                            .labelStyle(.titleAndIcon)
                            .font(.footnote.monospacedDigit())
                            .foregroundStyle(progress.isComplete ? Color.accentColor : Color.textSecondary)
                    }
                    if isCompact {
                        if isOverdue { OverdueBadge() }
                    } else if let due = task.dueDate {
                        Text(due, format: .dateTime.month().day())
                            .font(.footnote)
                            .foregroundStyle(!done && due < Calendar.current.startOfDay(for: .now) ? Color.red : Color.textSecondary)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            // Label is the title alone so the row can be found by it; extras go in the value.
            .accessibilityLabel(task.title)
            .accessibilityValue(accessibilityDetails)
            .accessibilityHint("打开任务详情")
            .accessibilityIdentifier(done ? "completedTaskRow" : "taskRow")

            if canExpand {
                // Reserve the slot on rows without subtasks so the date column stays aligned.
                Button { onToggleExpanded?() } label: {
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Color.textSecondary)
                        .rotationEffect(.degrees(task.subtasksExpanded ? 90 : 0))
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.horizontal, -12)
                .opacity(showsChevron ? 1 : 0)
                .disabled(!showsChevron)
                .accessibilityHidden(!showsChevron)
                .accessibilityLabel(task.subtasksExpanded ? "收起子任务" : "展开子任务")
                .accessibilityIdentifier("expandSubtasks")
            }
        }
        .padding(.vertical, 4)
    }

    private var accessibilityDetails: String {
        var parts: [String] = []
        if task.status == .completed { parts.append("已完成") }
        if isCompact {
            if isOverdue { parts.append("逾期") }
        } else {
            if let listName { parts.append(listName) }
            if let due = task.dueDate { parts.append("截止 \(due.formatted(.dateTime.month().day()))") }
        }
        if progress.isShown { parts.append(progress.accessibilityText) }
        if task.priority != .none { parts.append("优先级\(task.priority.title)") }
        return parts.joined(separator: "，")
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

/// Soft badge for overdue tasks in the task center: warm color, no day count.
struct OverdueBadge: View {
    var body: some View {
        Text("逾期")
            .font(.caption.weight(.medium))
            .foregroundStyle(Color.overdueBadgeText)
            .padding(.horizontal, 7)
            .padding(.vertical, 2)
            .background(Color.overdueBadgeFill, in: RoundedRectangle(cornerRadius: 6))
            .accessibilityHidden(true)
    }
}

struct AddButton: View {
    var label = "添加任务"
    var identifier = "addTask"
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "plus")
                .font(.title2.weight(.semibold))
                .foregroundStyle(Color.onBrand)
                .frame(width: 56, height: 56)
                .background(Circle().fill(Color.accentColor))
                // Spec 8.4: 0 6 20 rgba(80,120,70,0.25).
                .shadow(color: Color(red: 80 / 255, green: 120 / 255, blue: 70 / 255).opacity(0.25), radius: 10, y: 6)
        }
        .buttonStyle(PressScaleStyle())
        .accessibilityLabel(label)
        .accessibilityIdentifier(identifier)
    }
}

struct ToastView: View {
    let message: String
    /// Nil for a plain message without an action.
    let actionTitle: String?
    let action: () -> Void

    @AccessibilityFocusState private var actionFocused: Bool

    var body: some View {
        HStack(spacing: 16) {
            Text(message)
                .accessibilityIdentifier(actionTitle == nil ? "leaveHint" : "toastMessage")
            if let actionTitle {
                Button(actionTitle, action: action)
                    .fontWeight(.semibold)
                    .frame(minWidth: 44, minHeight: 44)
                    .accessibilityIdentifier("undo")
                    .accessibilityFocused($actionFocused)
            }
        }
        .task {
            // Let a closing sheet finish first, then move VoiceOver to the undo button.
            guard actionTitle != nil, UIAccessibility.isVoiceOverRunning else { return }
            try? await Task.sleep(for: .milliseconds(500))
            actionFocused = true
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
