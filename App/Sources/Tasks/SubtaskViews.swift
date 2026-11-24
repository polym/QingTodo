import QingCore
import SwiftData
import SwiftUI

// Subtask building blocks: the expandable rows on list pages and the section in task detail.

/// Checkbox for a subtask, one size smaller than the task checkbox, with the same 44pt hit area.
struct SubtaskCheckbox: View {
    let subtask: Subtask
    var isEnabled = true

    var body: some View {
        Button {
            withAnimation { subtask.toggle() }
        } label: {
            ZStack {
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .strokeBorder(subtask.isDone ? Color.brandCheck : Color.textSecondary, lineWidth: 1.5)
                if subtask.isDone {
                    RoundedRectangle(cornerRadius: 5, style: .continuous).fill(Color.brandCheck)
                    Image(systemName: "checkmark")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(Color.onBrand)
                }
            }
            .frame(width: 17, height: 17)
            .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .sensoryFeedback(.impact(weight: .light), trigger: subtask.isDone) { _, isDone in isDone }
        .padding(.horizontal, -13)
        .accessibilityLabel(subtask.isDone ? "标记为未完成" : "标记为完成")
        .accessibilityIdentifier("subtaskCheckbox")
    }
}

extension EnvironmentValues {
    /// Proxy of the list hosting subtask add fields, so each add can keep the field in view.
    @Entry var subtaskScroll: ScrollViewProxy?
}

extension View {
    /// Apply to a list with subtask add fields: after each add the field scrolls back above
    /// the keyboard, so the new item and the next input stay visible.
    func followsSubtaskAdds() -> some View {
        ScrollViewReader { proxy in environment(\.subtaskScroll, proxy) }
    }
}

/// Text field that adds subtasks in a row: it stays focused after each submit.
struct SubtaskAddField: View {
    @Environment(\.modelContext) private var context
    @Environment(\.subtaskScroll) private var scroll
    let task: TaskItem
    let identifier: String
    var placeholder = "添加子任务"
    var focus: FocusState<UUID?>.Binding

    @State private var text = ""

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "plus")
                .foregroundStyle(Color.accentColor)
                .frame(width: 20)
            // Vertical axis: Return types a newline instead of ending editing, so the keyboard
            // stays up between items and keys typed right after Return are not lost.
            TextField(placeholder, text: $text, axis: .vertical)
                .focused(focus, equals: task.id)
                .submitLabel(.done)
                .onChange(of: text) { _, new in
                    guard new.contains("\n") else { return }
                    text = new.replacingOccurrences(of: "\n", with: "")
                    submit()
                }
                .accessibilityIdentifier(identifier)
        }
        .font(.subheadline)
        .frame(minHeight: 44)
        .id(scrollID)
    }

    private var scrollID: String { "subtaskAdd-\(task.id)" }

    private func submit() {
        guard TaskStore.addSubtask(titled: text, to: task, in: context) != nil else { return }
        text = ""
        // The new row pushes the field down; once laid out, scroll the least that shows it
        // again (no anchor), so a field still in view does not push the panel header away.
        guard let scroll else { return }
        let id = scrollID
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(50))
            withAnimation { scroll.scrollTo(id) }
        }
    }
}

/// A task row plus, when expanded, its subtasks and an inline add field as separate list rows,
/// so each subtask can be swiped on its own. Used on list, Today and Calendar pages.
struct ExpandableTaskRows: View {
    let task: TaskItem
    var isCompact = false
    var isOverdue = false
    let feedback: CompletionFeedback
    var focus: FocusState<UUID?>.Binding
    let onOpen: () -> Void
    let onSetDate: () -> Void

    /// Expanded rows stay while the completion animation plays, then leave with the task.
    private var showsSubtasks: Bool {
        task.subtasksExpanded
            && (SubtaskRules.isEditable(parent: task) || feedback.fadingIDs.contains(task.id))
    }

    var body: some View {
        let done = task.status == .completed
        TaskRow(
            task: task,
            onToggle: { feedback.complete(task) },
            onOpen: onOpen,
            onToggleExpanded: { setExpanded(!task.subtasksExpanded) },
            isCompact: isCompact,
            isOverdue: isOverdue
        )
        .taskSwipeActions(task, onAddSubtask: expandAndFocus, onSetDate: onSetDate)
        .taskCard(showsSubtasks ? .top : .whole, priority: task.priority, isDone: done, taskID: task.id)

        if showsSubtasks {
            ForEach(SubtaskRules.visible(task.subtasks ?? [])) { subtask in
                HStack(spacing: 12) {
                    SubtaskCheckbox(subtask: subtask, isEnabled: SubtaskRules.isEditable(parent: task))
                    Button(action: onOpen) {
                        Text(subtask.title)
                            .font(.subheadline)
                            .strikethrough(subtask.isDone)
                            .foregroundStyle(subtask.isDone ? Color.textSecondary : .primary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("打开任务详情")
                }
                .padding(.leading, 38)
                .swipeActions(edge: .trailing) {
                    Button("删除", systemImage: "trash", role: .destructive) { feedback.delete(subtask) }
                }
                .taskCard(.middle, priority: task.priority, isDone: done, taskID: task.id)
            }
            SubtaskAddField(task: task, identifier: "subtaskInlineAddField", focus: focus)
                .padding(.leading, 38)
                .taskCard(.bottom, priority: task.priority, isDone: done, taskID: task.id)
        }
    }

    /// Rows, corners and card background change in one frame. List animates row insertion
    /// and row background apart, which showed a squared half card; only the chevron animates.
    private func setExpanded(_ expanded: Bool) {
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) { task.subtasksExpanded = expanded }
    }

    private func expandAndFocus() {
        setExpanded(true)
        // The add field is inserted by this update; focus it once it is in the hierarchy.
        let focus = focus
        let id = task.id
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(100))
            focus.wrappedValue = id
        }
    }
}

/// The "Subtasks" section of task detail. Read-only unless the task is open (spec Q3).
struct SubtaskSection: View {
    /// Goal detail calls the same items "检查项".
    var title = "子任务"
    let task: TaskItem
    let feedback: CompletionFeedback
    var focus: FocusState<UUID?>.Binding

    var body: some View {
        let subtasks = SubtaskRules.visible(task.subtasks ?? [])
        let editable = SubtaskRules.isEditable(parent: task)

        if editable || !subtasks.isEmpty {
            Section {
                ForEach(subtasks) { subtask in
                    HStack(spacing: 12) {
                        SubtaskCheckbox(subtask: subtask, isEnabled: editable)
                        SubtaskTitleField(subtask: subtask)
                            .font(.subheadline)
                            .disabled(!editable)
                    }
                    .subtaskRowInsets()
                    .deleteDisabled(!editable)
                    .moveDisabled(!editable)
                }
                .onDelete { offsets in
                    for index in offsets { feedback.delete(subtasks[index]) }
                }
                .onMove { SubtaskRules.move(subtasks, from: $0, to: $1) }

                if editable {
                    SubtaskAddField(task: task, identifier: "subtaskAddField", placeholder: "添加\(title)", focus: focus)
                        .subtaskRowInsets()
                }
            } header: {
                let progress = SubtaskRules.progress(subtasks)
                Text(progress.isShown ? "\(title) · \(progress.text)" : title)
            }
        }
    }
}

private extension View {
    /// 44pt content plus 2pt above and below, the height of a subtask row in the task list.
    func subtaskRowInsets() -> some View {
        listRowInsets(EdgeInsets(top: 2, leading: 20, bottom: 2, trailing: 16))
    }
}

/// Inline title editor; a blank title reverts to the previous one, as for tasks.
struct SubtaskTitleField: View {
    let subtask: Subtask
    @State private var title = ""
    @FocusState private var focused: Bool

    var body: some View {
        TextField("子任务", text: $title)
            .strikethrough(subtask.isDone)
            .foregroundStyle(subtask.isDone ? Color.textSecondary : .primary)
            .focused($focused)
            .onSubmit(commit)
            .onChange(of: focused) { _, isFocused in if !isFocused { commit() } }
            .onAppear { title = subtask.title }
            .onDisappear(perform: commit)
    }

    private func commit() {
        if let normalized = QuickAdd.title(from: title) {
            subtask.title = normalized
        }
        title = subtask.title
    }
}
