import QingCore
import SwiftData
import SwiftUI

/// The Inbox page: tasks without a due date (ADR 0005), then a collapsible "Completed" group.
struct TaskListView: View {
    @Environment(\.modelContext) private var context
    let list: TaskList

    @State private var feedback = CompletionFeedback()
    @Environment(EditPanelPresenter.self) private var editPanel
    /// The sections as they were when the edit panel opened; cards stay put while editing.
    @State private var frozen: (open: [TaskItem], completed: [TaskItem])?
    /// Task whose "set date" swipe action is showing the preset dialog.
    @State private var dateTarget: TaskItem?
    /// Task whose inline "add subtask" field has focus.
    @FocusState private var subtaskFocus: UUID?
    @State private var composerExpanded = false

    /// Open tasks plus ones still playing their completion animation, in the list's sort mode.
    private var openSection: [TaskItem] {
        list.sortMode.inboxEffective.sorted(
            (list.tasks ?? [])
                .filter { InboxQuery.isShown($0) && ($0.status == .open || feedback.fadingIDs.contains($0.id)) }
        )
    }

    private var completedSection: [TaskItem] {
        guard !list.hideCompleted else { return [] }
        return InboxQuery.completedTasks(list.tasks ?? []).filter { !feedback.fadingIDs.contains($0.id) }
    }

    var body: some View {
        let open = frozen?.open ?? openSection
        let completed = frozen?.completed ?? completedSection

        Group {
                List {
                    OverviewCardRow(card: .inbox(list.tasks ?? []))
                    if open.isEmpty && completed.isEmpty {
                        EmptyIllustration(emoji: "📥", text: "想到要做的事，\n先记在这里")
                    }
                    ForEach(open) { task in
                        ExpandableTaskRows(
                            task: task,
                            feedback: feedback,
                            focus: $subtaskFocus,
                            onOpen: { openPanel(task) },
                            onSetDate: { dateTarget = task }
                        )
                    }
                    if !completed.isEmpty {
                        Section {
                            if !list.completedCollapsed {
                                ForEach(completed) { task in
                                    TaskRow(task: task, onToggle: { reopen(task) }, onOpen: { openPanel(task) })
                                        .taskSwipeActions(task) { dateTarget = task }
                                        .taskCard(taskID: task.id)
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
                .dismissesComposer(when: composerExpanded) { composerExpanded = false }
                .scrollContentBackground(.hidden)
                .followsSubtaskAdds()
                .pageBackground()
        }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 0) {
                ToastSlot(feedback: feedback)
                ComposerBar(page: .inbox, now: .now, isExpanded: $composerExpanded) { text, due, priority in
                    feedback.add(text, due: due, priority: priority, to: list, from: .inbox, now: .now, in: context)
                }
            }
        }
        .scrollDisabled(editPanel.isOpen)
        .onChange(of: editPanel.task?.id) { _, id in
            if id == nil { withAnimation { frozen = nil } }
        }
        .quickDateDialog(for: $dateTarget) { task in
            if let hint = LeaveHint.message(page: .inbox, newDueDate: task.dueDate, now: .now) {
                feedback.showHint(hint)
            }
        }
    }

    private func openPanel(_ task: TaskItem) {
        frozen = (openSection, completedSection)
        editPanel.open(task, from: .inbox, feedback: feedback)
    }

    private func reopen(_ task: TaskItem) {
        withAnimation { task.reopen() }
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
