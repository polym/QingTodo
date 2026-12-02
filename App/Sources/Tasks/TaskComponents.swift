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

    /// `at` keeps an earlier completion time when a task reopened in the edit panel is
    /// checked again, so its calendar entry stays on the day it was done.
    func complete(_ task: TaskItem, at date: Date = .now) {
        let id = task.id
        fadingIDs.insert(id)
        task.complete(at: date)
        show("已完成") { task.reopen() }
        Task {
            try? await Task.sleep(for: .milliseconds(300))
            _ = withAnimation(.easeOut(duration: 0.25)) { fadingIDs.remove(id) }
        }
    }

    /// Won't do, from the edit panel menu; undo reopens it.
    func markWontDo(_ task: TaskItem) {
        withAnimation { task.markWontDo() }
        show("已放弃") { task.reopen() }
    }

    /// Moves a task to the trash from the edit panel menu; undo takes it back out.
    func trash(_ task: TaskItem) {
        withAnimation { task.trash(at: .now) }
        show("已移到垃圾桶") { task.restore() }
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

    /// Every check-in goes through here: light haptic, an undo toast, and the new total
    /// read out by VoiceOver. Undo removes the check-in and its generated task. The check-in
    /// that reaches the total gets a success haptic and the celebration card first; its toast
    /// waits until the card closes.
    func checkIn(_ goal: TaskItem, amount: Int, in context: ModelContext) {
        let before = goal.goalProgress.done
        guard let checkIn = withAnimation(.default, { try? TaskStore.checkIn(goal, amount: amount, in: context) }) else { return }
        let showToast: () -> Void = { [weak self] in
            self?.show(
                CheckInRules.toastMessage(goal: goal.title, amount: amount, unit: goal.goalUnit),
                announcement: CheckInRules.announcement(amount: amount, total: goal.goalProgress.done, unit: goal.goalUnit)
            ) { try? TaskStore.undoCheckIn(checkIn, in: context) }
        }
        if CheckInRules.crossesTarget(before: before, amount: amount, target: goal.goalTarget ?? 0) {
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            afterCelebration = showToast
            withAnimation { celebratingGoal = goal }
        } else {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            showToast()
        }
    }

    /// The goal whose check-in just reached its total, while its celebration card is up.
    private(set) var celebratingGoal: TaskItem?
    @ObservationIgnored private var afterCelebration: (() -> Void)?

    /// Closes the celebration card ("继续打卡" or "完成目标"), then shows the check-in toast,
    /// or the goal-finished toast when the goal is completed.
    func endCelebration(completing: Bool, in context: ModelContext) {
        guard let goal = celebratingGoal else { return }
        withAnimation { celebratingGoal = nil }
        let toast = afterCelebration
        afterCelebration = nil
        if completing { complete(goal: goal, in: context) } else { toast?() }
    }

    /// Deletes a check-in from the log together with its generated task (with undo).
    func undo(_ checkIn: GoalCheckIn, in context: ModelContext) {
        withAnimation { try? TaskStore.undoCheckIn(checkIn, in: context) }
        show("已撤销打卡") { try? TaskStore.restoreCheckIn(checkIn, in: context) }
    }

    /// Moves a check-in (and its generated task) to another time; undo moves it back.
    /// Nothing happens when the time did not change. Returns whether the check-in moved.
    @discardableResult
    func move(_ checkIn: GoalCheckIn, to date: Date, in context: ModelContext) -> Bool {
        let moved = withAnimation(.default, { try? TaskStore.moveCheckIn(checkIn, to: date, in: context) })
        guard let original = moved.flatMap({ $0 }) else { return false }
        show("已改到 \(CalendarFormat.dayLabel(date)) \(CalendarFormat.time(date))") {
            _ = try? TaskStore.moveCheckIn(checkIn, to: original, in: context)
        }
        return true
    }

    /// Adds a task from the composer bar. A task that lands on another page gets a leave
    /// hint; otherwise VoiceOver hears what was added.
    func add(
        _ text: String, due: Date?, priority: TaskPriority,
        to list: TaskList, from page: TaskPage, now: Date, in context: ModelContext
    ) {
        guard let task = withAnimation(.default, {
            TaskStore.addTask(titled: text, to: list, in: context, dueDate: due, priority: priority)
        }) else { return }
        if let hint = LeaveHint.message(page: page, newDueDate: due, now: now) {
            showHint(hint)
        } else {
            AccessibilityNotification.Announcement(ComposerRules.addedAnnouncement(title: task.title, due: due, now: now)).post()
        }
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

    /// UI tests run on slow simulators, where a 3 second toast can be gone before the
    /// test gets to look at it.
    private static let undoDuration: TimeInterval =
        ProcessInfo.processInfo.arguments.contains("-uiTesting") ? 10 : UndoToast.duration

    /// `announces: false` leaves VoiceOver to the caller (triage mode speaks the action and
    /// then moves focus to the next card, which a second announcement would interrupt).
    func show(_ message: String, announcement: String? = nil, announces: Bool = true, undo: @escaping () -> Void) {
        pendingUndo = undo
        withAnimation { toast = UndoToast(message: message, now: .now, duration: Self.undoDuration) }
        if announces { AccessibilityNotification.Announcement("\(announcement ?? message)，可撤销").post() }
    }

    /// Takes over a toast that is already counting down on another page (triage mode hands
    /// its last one to the Ideas list). Keeps its expiry and says nothing.
    func adopt(_ shown: UndoToast, undo: @escaping () -> Void) {
        pendingUndo = undo
        withAnimation { toast = shown }
    }

    func dismissWhenExpired(_ shown: UndoToast) async {
        // Assistive tech users need longer than the default to reach the undo button.
        // UI tests get the long duration too, so a slow simulator does not miss the toast.
        let assisted = UIAccessibility.isVoiceOverRunning || UIAccessibility.isSwitchControlRunning
            || ProcessInfo.processInfo.arguments.contains("-uiTesting")
        let remaining = assisted
            ? UndoToast.assistedDuration - (Self.undoDuration - shown.expiresAt.timeIntervalSinceNow)
            : shown.expiresAt.timeIntervalSinceNow
        try? await Task.sleep(for: .seconds(max(remaining, 0)))
        guard !Task.isCancelled, toast?.id == shown.id else { return }
        withAnimation { toast = nil }
        pendingUndo = nil
    }
}

/// The current toast of a page, for pages that place it themselves (above the composer bar).
struct ToastSlot: View {
    let feedback: CompletionFeedback
    var autoFocus = true

    var body: some View {
        if let toast = feedback.toast {
            ToastView(message: toast.message, actionTitle: feedback.canUndo ? "撤销" : nil, autoFocus: autoFocus) { feedback.undo() }
                .padding(.bottom, 8)
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .task(id: toast.id) { await feedback.dismissWhenExpired(toast) }
        }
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
    /// Called on checkbox tap: completes an open task or reopens a completed one.
    let onToggle: () -> Void
    /// Called on tapping the rest of the row: opens the task detail.
    let onOpen: () -> Void
    /// Set on pages where open tasks can show their subtasks under the row.
    var onToggleExpanded: (() -> Void)?
    /// Task center style: no due date, only an "overdue" badge when `isOverdue`.
    var isCompact = false
    var isOverdue = false

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(EditPanelPresenter.self) private var editPanel
    @Environment(FocusController.self) private var focus
    /// Where this card is on screen, handed to the edit panel so it can grow out of it.
    @State private var frame: CGRect = .zero

    private var progress: SubtaskProgress { SubtaskRules.progress(task.subtasks ?? []) }
    private var canExpand: Bool { onToggleExpanded != nil }
    /// An expanded row with no subtasks left must still be collapsible.
    private var showsChevron: Bool {
        SubtaskRules.isEditable(parent: task) && (progress.isShown || task.subtasksExpanded)
    }
    private var done: Bool { task.status == .completed }
    /// The priority tag sits right of the title, or in the badge row at accessibility sizes.
    private var showsTag: Bool { task.priority != .none && !done }
    /// Open tasks can be focused on straight from the card.
    private var canFocus: Bool { task.isActiveOpen && !task.isGoal && !task.isGenerated }
    private var focusCount: Int { focus.totals[task.id]?.count ?? 0 }

    var body: some View {
        HStack(spacing: 12) {
            TaskCheckbox(task: task, action: onToggle)

            Button {
                // The row sits inside the card's padding (see taskCard insets).
                editPanel.sourceFrame = frame.insetBy(dx: -16, dy: -10)
                onOpen()
            } label: {
                HStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(task.title)
                            .fontWeight(done ? .regular : .bold)
                            .strikethrough(done)
                            .foregroundStyle(done ? Color.textDone : .primary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        badges
                    }
                    if showsTag && !dynamicTypeSize.isAccessibilitySize {
                        PriorityTag(priority: task.priority)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            // Label is the title alone so the row can be found by it; extras go in the value.
            .accessibilityLabel(task.title)
            .accessibilityValue(accessibilityDetails)
            .accessibilityHint(task.isGenerated ? "打开目标详情" : "打开任务详情")
            .accessibilityIdentifier(done ? "completedTaskRow" : "taskRow")

            if canFocus {
                FocusPlayButton(title: task.title, isRunning: focus.isFocusing(on: task.id), isDimmed: focus.isBusy) {
                    focus.open(FocusTarget(kind: .task, id: task.id))
                }
                .padding(.horizontal, -6)
            }

            if canExpand {
                // Reserve the slot on rows without subtasks so tags stay aligned.
                Button { onToggleExpanded?() } label: {
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Color.textSecondary)
                        .rotationEffect(.degrees(task.subtasksExpanded ? 90 : 0))
                        .animation(.snappy(duration: 0.25), value: task.subtasksExpanded)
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
        // The card stays behind at 15% while the panel floats above it.
        .opacity(editPanel.task?.id == task.id ? 0.15 : 1)
        .background(GeometryReader { proxy in
            Color.clear
                .onAppear { frame = proxy.frame(in: .global) }
                .onChange(of: proxy.frame(in: .global)) { _, new in frame = new }
        })
    }

    /// Overdue, subtask progress, note and goal, in that order. Wraps when it does not fit.
    @ViewBuilder
    private var badges: some View {
        let hasNote = !task.note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let due = isCompact ? nil : task.dueDate
        let tagInRow = showsTag && dynamicTypeSize.isAccessibilitySize
        if (isCompact && isOverdue) || progress.isShown || hasNote || task.isGenerated || due != nil || tagInRow || focusCount > 0 {
            FlowLayout(spacing: 6) {
                if tagInRow { PriorityTag(priority: task.priority) }
                if isCompact && isOverdue { OverdueBadge() }
                if let due {
                    Badge(text: due.formatted(.dateTime.month().day()))
                }
                if progress.isShown {
                    Badge(text: progress.text, systemImage: "checklist", tint: progress.isComplete ? .goalInk : nil)
                }
                if hasNote { Badge(systemImage: "note.text") }
                if focusCount > 0 { Badge(text: "\(focusCount)", systemImage: "timer") }
                if task.isGenerated {
                    Badge(text: "目标", systemImage: "scope")
                }
            }
            .accessibilityHidden(true)
        }
    }

    private var accessibilityDetails: String {
        var parts: [String] = []
        if done { parts.append("已完成") }
        if isCompact {
            if isOverdue { parts.append("逾期") }
        } else if let due = task.dueDate {
            parts.append("截止 \(due.formatted(.dateTime.month().day()))")
        }
        if progress.isShown { parts.append(progress.accessibilityText) }
        if !task.note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { parts.append("有备注") }
        if task.isGenerated { parts.append("来自目标") }
        if focusCount > 0 { parts.append("已专注 \(focusCount) 个番茄") }
        if task.priority != .none { parts.append("优先级\(task.priority.title)") }
        return parts.joined(separator: "，")
    }
}

/// ▶ on a task card: opens the focus page for this task. Shows the countdown while this task
/// is being focused on, and is dimmed while another one is (a tap then shows that session).
struct FocusPlayButton: View {
    let title: String
    let isRunning: Bool
    let isDimmed: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Group {
                if isRunning {
                    FocusCountdown()
                        .font(.caption.weight(.bold))
                        .foregroundStyle(Color.onGoalAction)
                        .padding(.horizontal, 9)
                        .frame(height: 30)
                        .background(.actionFill, in: Capsule())
                } else {
                    Image(systemName: "play.fill")
                        .font(.caption)
                        .foregroundStyle(Color.goalInk)
                        .frame(width: 30, height: 30)
                        .background(Color.surfaceChip, in: Circle())
                        .opacity(isDimmed ? 0.4 : 1)
                }
            }
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isRunning ? "回到专注：\(title)" : "开始专注：\(title)")
        .accessibilityIdentifier("taskFocus")
    }
}

/// 24pt round checkbox stroked in the priority color, with a 44pt hit area.
struct TaskCheckbox: View {
    let task: TaskItem
    let action: () -> Void

    var body: some View {
        let done = task.status == .completed
        Button(action: action) {
            ZStack {
                Circle()
                    .strokeBorder(done ? Color.goalAction : Color.priority(task.priority), lineWidth: 2.5)
                if done {
                    Circle().fill(.actionFill)
                    Image(systemName: "checkmark")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(Color.onGoalAction)
                }
            }
            .frame(width: 24, height: 24)
            // Spec 8.6: bounce on completion.
            .scaleEffect(done ? 1 : 0.98)
            .animation(.spring(response: 0.3, dampingFraction: 0.5), value: done)
            .frame(width: 44, height: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.impact(weight: .light), trigger: done) { _, isDone in isDone }
        .padding(.horizontal, -9)
        .accessibilityLabel(done ? "标记为未完成：\(task.title)" : "完成：\(task.title)")
        .accessibilityValue(done ? "已完成" : "未完成")
        .accessibilityIdentifier("taskCheckbox")
    }
}

/// "高 / 中 / 低": high is filled orange, medium a gray outline, low gray text only.
struct PriorityTag: View {
    let priority: TaskPriority

    var body: some View {
        Text(priority.title)
            .font(.caption.weight(priority == .high ? .heavy : .semibold))
            .foregroundStyle(priority == .high ? Color.onPriority : Color.goalInkSecondary)
            .padding(.horizontal, priority == .low ? 2 : 6)
            .padding(.vertical, 1)
            .background(priority == .high ? Color.priority(.high) : .clear, in: RoundedRectangle(cornerRadius: 7))
            .overlay {
                if priority == .medium {
                    RoundedRectangle(cornerRadius: 7).strokeBorder(Color.goalInkSecondary, lineWidth: 1.5)
                }
            }
            .accessibilityHidden(true)
    }
}

/// Small pill in a task card's badge row.
struct Badge: View {
    var text: String?
    var systemImage: String?
    var fill: Color = .surfaceChip
    var tint: Color?

    var body: some View {
        HStack(spacing: 3) {
            if let systemImage { Image(systemName: systemImage) }
            if let text { Text(text).monospacedDigit() }
        }
        .font(.caption.weight(.medium))
        .foregroundStyle(tint ?? Color.goalInkSecondary)
        .padding(.horizontal, 7)
        .padding(.vertical, 2)
        .background(fill, in: RoundedRectangle(cornerRadius: 8))
    }
}

/// Lays children out left to right and wraps to a new line when the width runs out.
struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = arrange(subviews, width: proposal.width ?? .infinity)
        let height = rows.reduce(0) { $0 + $1.height } + spacing * CGFloat(max(rows.count - 1, 0))
        let width = rows.map(\.width).max() ?? 0
        return CGSize(width: proposal.width ?? width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in arrange(subviews, width: bounds.width) {
            var x = bounds.minX
            for index in row.indices {
                let size = subviews[index].sizeThatFits(.unspecified)
                subviews[index].place(at: CGPoint(x: x, y: y + (row.height - size.height) / 2), proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
            y += row.height + spacing
        }
    }

    private struct Row {
        var indices: [Int] = []
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    private func arrange(_ subviews: Subviews, width: CGFloat) -> [Row] {
        var rows: [Row] = [Row()]
        for index in subviews.indices {
            let size = subviews[index].sizeThatFits(.unspecified)
            let needed = rows[rows.count - 1].indices.isEmpty ? size.width : rows[rows.count - 1].width + spacing + size.width
            if needed > width, !rows[rows.count - 1].indices.isEmpty {
                rows.append(Row())
            }
            var row = rows[rows.count - 1]
            row.width = row.indices.isEmpty ? size.width : row.width + spacing + size.width
            row.height = max(row.height, size.height)
            row.indices.append(index)
            rows[rows.count - 1] = row
        }
        return rows.filter { !$0.indices.isEmpty }
    }
}

/// Where a list row sits in a task card: a card on its own, or one piece of a card
/// split into rows (a task with its subtasks expanded).
enum CardSegment {
    case whole, top, middle, bottom

    var roundsTop: Bool { self == .whole || self == .top }
    var roundsBottom: Bool { self == .whole || self == .bottom }
}

/// The flat white card behind a task row (unify DESIGN.md task-card).
struct TaskCardBackground: View {
    let segment: CardSegment
    /// The card's task, so it can dim while the edit panel shows that task.
    var taskID: UUID?

    @Environment(EditPanelPresenter.self) private var editPanel
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        let radius: CGFloat = 16
        let shape = UnevenRoundedRectangle(
            topLeadingRadius: segment.roundsTop ? radius : 0,
            bottomLeadingRadius: segment.roundsBottom ? radius : 0,
            bottomTrailingRadius: segment.roundsBottom ? radius : 0,
            topTrailingRadius: segment.roundsTop ? radius : 0,
            style: .continuous
        )
        Group {
            if segment == .whole {
                Color.clear.paperCard(cornerRadius: radius)
            } else {
                shape
                    .fill(Color.card)
                    .overlay {
                        if contrast == .increased {
                            shape.strokeBorder(Color.goalInkSecondary, lineWidth: 1)
                        }
                    }
            }
        }
            .opacity(taskID != nil && editPanel.task?.id == taskID ? 0.15 : 1)
            .padding(.horizontal, 13)
            .padding(.top, segment.roundsTop ? 4 : 0)
            .padding(.bottom, segment.roundsBottom ? 4 : 0)
    }
}

extension View {
    /// Turns a list row into (a piece of) a floating task card.
    func taskCard(_ segment: CardSegment = .whole, taskID: UUID? = nil) -> some View {
        listRowBackground(TaskCardBackground(segment: segment, taskID: taskID))
            .listRowSeparator(.hidden)
            .listRowInsets(EdgeInsets(
                top: segment.roundsTop ? 14 : 2,
                leading: 29,
                bottom: segment.roundsBottom ? 14 : 2,
                trailing: 25
            ))
    }
}

/// "逾期" badge, same as the other badges (palette DESIGN.md), no day count.
struct OverdueBadge: View {
    var text = "逾期"
    /// Task cards say "逾期" in their own label; the edit panel's badge is read on its own.
    var hidden = true

    var body: some View {
        Text(text)
            .font(.caption.weight(.medium))
            .foregroundStyle(Color.goalInkSecondary)
            .padding(.horizontal, 7)
            .padding(.vertical, 2)
            .background(Color.surfaceChip, in: RoundedRectangle(cornerRadius: 8))
            .accessibilityHidden(hidden)
    }
}

struct ToastView: View {
    let message: String
    /// Nil for a plain message without an action.
    let actionTitle: String?
    /// Moves VoiceOver to the undo button. Off in triage mode, where focus belongs to the card.
    var autoFocus = true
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
            guard autoFocus, actionTitle != nil, UIAccessibility.isVoiceOverRunning else { return }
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

/// The ink overview block (unify DESIGN.md overview-block): first list row of the task center
/// and the Inbox, and the first block of each calendar day. Optional ring or trailing button.
struct OverviewCardRow: View {
    struct Action {
        let title: String
        let label: String
        let inputLabels: [String]
        let identifier: String
        let run: () -> Void
    }

    let card: OverviewCard
    var identifier = "heroCard"
    var action: Action?
    /// The calendar block stands in for the day header, so VoiceOver can jump to it.
    var isHeader = false

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 12) {
                    if let ring = card.ring { ProgressRing(ring: ring, showsText: false) }
                    text
                    button
                }
            } else {
                HStack(spacing: 12) {
                    text
                    if let ring = card.ring { ProgressRing(ring: ring, showsText: true) }
                    button
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .anchorCard(cornerRadius: 20)
        .accessibilityElement(children: .contain)
        .listRowBackground(Color.clear)
        .listRowSeparator(.hidden)
        .listRowInsets(EdgeInsets(top: 8, leading: 13, bottom: 8, trailing: 13))
    }

    private var text: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(card.title).font(.caption).foregroundStyle(Color.onAnchorSecondary)
            OverviewHeadline(number: card.number, unit: card.unit, headline: card.headline)
            if let detail = card.detail {
                Text(detail).font(.caption).foregroundStyle(Color.onAnchorSecondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(card.spoken)
        .accessibilityAddTraits(isHeader ? .isHeader : [])
        .accessibilityIdentifier(identifier)
    }

    @ViewBuilder
    private var button: some View {
        if let action {
            Button(action: action.run) {
                HStack(spacing: 4) {
                    Text(action.title)
                    Image(systemName: "arrow.right")
                }
                .frame(maxWidth: dynamicTypeSize.isAccessibilitySize ? .infinity : nil)
            }
            .buttonStyle(.paperAction)
            .accessibilityLabel(action.label)
            .accessibilityInputLabels(action.inputLabels)
            .accessibilityIdentifier(action.identifier)
        }
    }
}

/// The anchor's big line: an orange number with its unit after it, or the plain sentence.
struct OverviewHeadline: View {
    let number: Int?
    let unit: String
    let headline: String

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if let number {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text("\(number)")
                    .font(.system(size: 30, weight: .black, design: .rounded))
                    .foregroundStyle(Color.anchorNumber)
                    .contentTransition(.numericText(value: Double(number)))
                    .animation(reduceMotion ? nil : .snappy(duration: 0.3), value: number)
                Text(unit).font(.subheadline.weight(.bold))
            }
        } else {
            Text(headline).font(.title3.weight(.black))
        }
    }
}

/// Primary button: orange gradient, ink label, sinks 1pt with a light tap when pressed
/// (palette DESIGN.md `button`).
struct PaperActionStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.heavy))
            .foregroundStyle(Color.onGoalAction)
            .padding(.horizontal, 12)
            .frame(minHeight: 36)
            .background(.actionFill, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 12, style: .continuous).inset(by: 0.5)
                    .stroke(LinearGradient(colors: [.white.opacity(0.4), .clear], startPoint: .top, endPoint: .center), lineWidth: 1)
            }
            .shadow(color: Color.goalAction.opacity(configuration.isPressed ? 0 : 0.25), radius: 2, y: 2)
            .offset(y: configuration.isPressed && !reduceMotion ? 1 : 0)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
            .sensoryFeedback(.impact(weight: .light), trigger: configuration.isPressed) { _, pressed in pressed }
    }
}

extension ButtonStyle where Self == PaperActionStyle {
    static var paperAction: PaperActionStyle { PaperActionStyle() }
}

/// Orange-outlined secondary button, e.g. a goal tile's +N (palette DESIGN.md `secondary-button`).
struct PaperSecondaryStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.heavy))
            .foregroundStyle(Color.accentText)
            .padding(.horizontal, 10)
            .frame(minHeight: 30)
            .background(Color.card, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Color.goalAction, lineWidth: 1.5)
            }
            .opacity(configuration.isPressed ? 0.7 : 1)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
    }
}

/// Light orange label that only shows state, such as "🏅 1 个已达成" (palette DESIGN.md `status-tag`).
/// On the brown anchor it turns into a translucent orange chip with light text.
struct StatusTag: View {
    let text: String
    var onAnchor = false

    var body: some View {
        Text(text)
            .font(.caption.weight(.heavy))
            .foregroundStyle(onAnchor ? Color.anchorTagText : Color.accentText)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(onAnchor ? Color.goalAction.opacity(0.24) : Color.accentSoft,
                        in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}

/// 56pt completion ring on the anchor: an orange arc on a faint light track, the count in its center.
private struct ProgressRing: View {
    let ring: OverviewCard.Ring
    let showsText: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            Circle().stroke(Color.onAnchor.opacity(0.16), lineWidth: 6)
            Circle()
                .trim(from: 0, to: ring.fraction)
                .stroke(Color.goalAction, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(reduceMotion ? nil : .easeOut(duration: 0.4), value: ring.fraction)
            if showsText {
                Text(ring.text)
                    .font(.footnote.weight(.bold).monospacedDigit())
                    .fontDesign(.rounded)
                    .dynamicTypeSize(...DynamicTypeSize.xxLarge)
            }
        }
        .frame(width: 56, height: 56)
        .accessibilityHidden(true)
    }
}
