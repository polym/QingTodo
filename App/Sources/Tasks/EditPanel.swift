import QingCore
import SwiftData
import SwiftUI

/// Which task the edit panel shows, and for which page. Lives at the root so the panel
/// covers the navigation bar and the tab bar (task-page EXPERIENCE.md, "编辑面板").
@MainActor
@Observable
final class EditPanelPresenter {
    private(set) var task: TaskItem?
    @ObservationIgnored private(set) var page: TaskPage = .taskCenter
    @ObservationIgnored private(set) var feedback: CompletionFeedback?
    @ObservationIgnored private var originalDue: Date?

    var isOpen: Bool { task != nil }

    func open(_ task: TaskItem, from page: TaskPage, feedback: CompletionFeedback) {
        self.page = page
        self.feedback = feedback
        originalDue = task.dueDate
        withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) { self.task = task }
    }

    /// Closes the panel. A task whose new due date moved it off the page gets a leave hint.
    func close(showingHint: Bool = true) {
        guard let task else { return }
        if showingHint, task.status == .open, task.deletedAt == nil,
           let hint = LeaveHint.afterEdit(page: page, from: originalDue, to: task.dueDate, now: .now) {
            feedback?.showHint(hint)
        }
        withAnimation(.easeOut(duration: 0.25)) { self.task = nil }
    }
}

/// Backdrop and panel shown over the whole app while a task is edited.
struct EditPanelOverlay: View {
    @Environment(EditPanelPresenter.self) private var presenter

    var body: some View {
        ZStack {
            if let task = presenter.task, let feedback = presenter.feedback {
                EditPanelScreen(task: task, feedback: feedback) { presenter.close(showingHint: $0) }
                    .id(task.id)
                    .transition(.opacity)
            }
        }
        // While the panel fades out, taps go to the page below, not to its chips.
        .allowsHitTesting(presenter.isOpen)
    }
}

private struct EditPanelScreen: View {
    @Bindable var task: TaskItem
    let feedback: CompletionFeedback
    let onClose: (_ showingHint: Bool) -> Void

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        ZStack {
            backdrop
            VStack(spacing: 0) {
                EditPanel(task: task, feedback: feedback, onClose: onClose)
                    .frame(maxHeight: 600)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                ToastSlot(feedback: feedback)
            }
        }
    }

    /// Blur plus a dim layer; opaque without blur under Reduce Transparency.
    private var backdrop: some View {
        ZStack {
            if reduceTransparency {
                Color.scrim.opacity(0.6)
            } else {
                Rectangle().fill(.ultraThinMaterial)
                Color.scrim.opacity(0.25)
            }
        }
        .ignoresSafeArea()
        .contentShape(Rectangle())
        .onTapGesture { onClose(true) }
        .accessibilityHidden(true)
    }
}

/// The floating editor: title, note, due date, priority and subtasks. Every change is
/// written to the model at once; closing commits the title (a blank title reverts).
private struct EditPanel: View {
    @Bindable var task: TaskItem
    let feedback: CompletionFeedback
    let onClose: (_ showingHint: Bool) -> Void

    @Environment(\.colorSchemeContrast) private var contrast
    @State private var title = ""
    @State private var isPickingDate = false
    @FocusState private var focus: UUID?
    @FocusState private var titleFocused: Bool
    @AccessibilityFocusState private var titleA11yFocused: Bool

    private var isOpenTask: Bool { task.status == .open }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 26, style: .continuous)
        VStack(spacing: 0) {
            Rectangle()
                .fill(Color.priority(task.priority))
                .frame(height: 6)
                .accessibilityHidden(true)
            List {
                header
                if let due = task.dueDate, isOpenTask, due < Calendar.current.startOfDay(for: .now) {
                    Text("逾期 · 原定 \(due.formatted(.dateTime.month().day()))")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(Color.overdueBadgeText)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(Color.overdueBadgeFill, in: RoundedRectangle(cornerRadius: 6))
                        .panelRow()
                }
                TextField("添加备注", text: $task.note, axis: .vertical)
                    .lineLimit(1...10)
                    .font(.subheadline)
                    .padding(10)
                    .background(Color.surfaceNote, in: RoundedRectangle(cornerRadius: 10))
                    .accessibilityIdentifier("panelNote")
                    .panelRow()
                dateSection
                prioritySection
                subtaskSection
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .environment(\.defaultMinListRowHeight, 0)
        }
        .background(Color.card)
        .clipShape(shape)
        .overlay {
            if contrast == .increased { shape.strokeBorder(Color.textSecondary, lineWidth: 1) }
        }
        .shadow(color: .black.opacity(0.25), radius: 30, y: 24)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape) { close() }
        .accessibilityIdentifier("editPanel")
        .onAppear {
            title = task.title
            titleA11yFocused = true
        }
    }

    // MARK: Header

    private var header: some View {
        HStack(spacing: 12) {
            TaskCheckbox(task: task) {
                if task.status == .completed {
                    withAnimation { task.reopen() }
                } else {
                    feedback.complete(task)
                }
            }
            TextField("任务标题", text: $title, axis: .vertical)
                .font(.title3.bold())
                .focused($titleFocused)
                .accessibilityFocused($titleA11yFocused)
                .onSubmit(commitTitle)
                // Written as you type, so every way of closing keeps it; blank is not saved.
                .onChange(of: title) { _, new in
                    if let normalized = QuickAdd.title(from: new) { task.title = normalized }
                }
                .accessibilityIdentifier("panelTitle")
            Menu {
                if isOpenTask {
                    Button("放弃", systemImage: "xmark.circle") {
                        commitTitle()
                        onClose(false)
                        feedback.markWontDo(task)
                    }
                }
                Button("删除", systemImage: "trash", role: .destructive) {
                    commitTitle()
                    onClose(false)
                    feedback.trash(task)
                }
            } label: {
                Image(systemName: "ellipsis.circle")
                    .foregroundStyle(Color.textSecondary)
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel("更多操作")
            .accessibilityIdentifier("panelMore")
            Button("完成", action: close)
                .fontWeight(.semibold)
                .foregroundStyle(Color.brand)
                .frame(minWidth: 44, minHeight: 44)
                .keyboardShortcut(.cancelAction)
                .accessibilityIdentifier("panelDone")
        }
        .panelRow(top: 10)
        // Pulling the header down closes the panel, like tapping the backdrop.
        .gesture(
            DragGesture(minimumDistance: 20).onEnded { value in
                if value.translation.height > 80 { close() }
            }
        )
        .accessibilityAction(named: "收起") { close() }
    }

    // MARK: Due date and priority

    private var dateSection: some View {
        let now = Date.now
        let custom = task.dueDate != nil && QuickDate.highlighted(for: task.dueDate, now: now) == nil
        return Group {
            sectionLabel("截止日期")
            FlowLayout(spacing: 8) {
                ForEach([QuickDate.today, .tomorrow, .nextMonday], id: \.self) { preset in
                    let selected = QuickDate.highlighted(for: task.dueDate, now: now) == preset
                    Chip(title: preset.title, isSelected: selected) {
                        withAnimation { task.dueDate = preset.toggled(current: task.dueDate, now: now) }
                    }
                    .accessibilityHint(selected ? "再次轻点清除日期" : "")
                    .accessibilityIdentifier("panelDate.\(preset.identifier)")
                }
                Chip(
                    title: custom ? task.dueDate!.formatted(.dateTime.month().day()) : "选日期",
                    systemImage: "calendar",
                    isSelected: custom || isPickingDate
                ) {
                    // The calendar needs the room the keyboard takes.
                    titleFocused = false
                    focus = nil
                    withAnimation { isPickingDate.toggle() }
                }
                .accessibilityLabel("选择日期")
                .accessibilityHint("展开日历")
                .accessibilityIdentifier("panelDate.pick")
            }
            .panelRow()
            if isPickingDate {
                DatePicker(
                    "截止日期",
                    selection: Binding(get: { task.dueDate ?? now }, set: { task.dueDate = Calendar.current.startOfDay(for: $0) }),
                    displayedComponents: .date
                )
                .datePickerStyle(.graphical)
                .tint(Color.brand)
                .labelsHidden()
                .panelRow()
            }
        }
    }

    private var prioritySection: some View {
        Group {
            sectionLabel("优先级")
            FlowLayout(spacing: 8) {
                ForEach([TaskPriority.high, .medium, .low, .none], id: \.self) { value in
                    Chip(title: value.title, dot: Color.priority(value), isSelected: task.priority == value,
                         selectedBorder: Color.priority(value)) {
                        withAnimation { task.priority = value }
                    }
                    .accessibilityLabel("\(value.title)优先级")
                    .accessibilityIdentifier("panelPriority.\(value.identifier)")
                }
            }
            .panelRow()
        }
    }

    // MARK: Subtasks (spec-subtasks rules, moved here from task detail)

    @ViewBuilder
    private var subtaskSection: some View {
        let subtasks = SubtaskRules.visible(task.subtasks ?? [])
        let editable = SubtaskRules.isEditable(parent: task)
        if editable || !subtasks.isEmpty {
            let progress = SubtaskRules.progress(subtasks)
            sectionLabel(progress.isShown ? "子任务 \(progress.text)" : "子任务")
            ForEach(subtasks) { subtask in
                HStack(spacing: 12) {
                    SubtaskCheckbox(subtask: subtask, isEnabled: editable)
                    SubtaskTitleField(subtask: subtask)
                        .font(.subheadline)
                        .disabled(!editable)
                }
                .padding(.leading, 4)
                .panelRow(top: 0, bottom: 0)
                .deleteDisabled(!editable)
                .moveDisabled(!editable)
            }
            .onDelete { offsets in
                for index in offsets { feedback.delete(subtasks[index]) }
            }
            .onMove { SubtaskRules.move(subtasks, from: $0, to: $1) }
            if editable {
                SubtaskAddField(task: task, identifier: "subtaskAddField", focus: $focus)
                    .font(.subheadline)
                    .frame(minHeight: 44)
                    .padding(.leading, 6)
                    .panelRow(top: 0)
            }
        }
    }

    private func sectionLabel(_ text: String) -> some View {
        Text(text)
            .font(.caption)
            .foregroundStyle(Color.textSecondary)
            .accessibilityAddTraits(.isHeader)
            .panelRow(top: 10, bottom: 0)
    }

    // MARK: Actions

    private func commitTitle() {
        if let normalized = QuickAdd.title(from: title) {
            task.title = normalized
        }
        title = task.title
    }

    private func close() {
        commitTitle()
        onClose(true)
    }
}

private extension View {
    /// A borderless row inside the panel's list.
    func panelRow(top: CGFloat = 4, bottom: CGFloat = 4) -> some View {
        listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
            .listRowInsets(EdgeInsets(top: top, leading: 16, bottom: bottom, trailing: 12))
    }
}

extension Color {
    /// Dim layer behind the edit panel.
    static let scrim = Color(light: 0x1E281C, dark: 0x000000)
}
