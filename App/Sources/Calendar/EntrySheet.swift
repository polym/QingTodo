import QingCore
import SwiftUI

/// What the entry sheet asks the calendar to do once the sheet has closed. Undo runs
/// after the sheet is gone because undoing a goal entry deletes the task it shows.
enum EntrySheetAction {
    case openTask(TaskItem)
    case openGoal(TaskItem)
    case undo(TaskItem)
}

/// Read-only details of a completed task, with a link to where it can be edited and a
/// single undo for a mistaken completion.
struct EntrySheet: View {
    let task: TaskItem
    let onAction: (EntrySheetAction) -> Void

    @Environment(\.dismiss) private var dismiss
    @AccessibilityFocusState private var titleFocused: Bool

    var body: some View {
        let kind = CalendarEntryKind(task)
        NavigationStack {
            List {
                Section {
                    Text(task.title)
                        .font(.title3.bold())
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityFocused($titleFocused)
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets(top: 0, leading: 4, bottom: 0, trailing: 4))
                }
                Section {
                    if let completedAt = task.completedAt {
                        infoRow("完成于 \(completedAt.formatted(.dateTime.month().day().hour().minute()))")
                    }
                    details(for: kind)
                }
                actions(for: kind)
            }
            .listSectionSpacing(.compact)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
            .navigationBarTitleDisplayMode(.inline)
        }
        .presentationDetents([.medium, .large])
        .onAppear { titleFocused = true }
    }

    @ViewBuilder
    private func details(for kind: CalendarEntryKind) -> some View {
        switch kind {
        case .task:
            let due = task.dueDate.map { "截止 \($0.formatted(.dateTime.month().day()))" } ?? "没有截止日"
            infoRow("\(due) · 清单：\(task.summaryGroup.title)")
            let progress = SubtaskRules.progress(task.subtasks ?? [])
            if progress.isShown {
                let titles = (task.subtasks ?? []).filter { $0.deletedAt == nil }.sorted { $0.sortOrder < $1.sortOrder }.map(\.title)
                infoRow("子任务 \(progress.text)", detail: titles.joined(separator: " · "))
            }
        case .checkIn(let goal):
            infoRow("目标：\(goal.title)", detail: "当前进度 \(goal.goalProgress.text)")
        case .goalCompletion(let goal):
            infoRow("完成了目标：\(goal.title)")
        case .orphanGoalTask:
            infoRow("来源目标已删除")
        }
    }

    @ViewBuilder
    private func actions(for kind: CalendarEntryKind) -> some View {
        switch kind {
        case .task:
            Section {
                link("在任务中打开") { run(.openTask(task)) }
                Button("标记为未完成", role: .destructive) { run(.undo(task)) }
            }
        case .checkIn(let goal):
            Section {
                link("在目标中打开") { run(.openGoal(goal)) }
                Button("撤销这次打卡", role: .destructive) { run(.undo(task)) }
            }
        case .goalCompletion(let goal):
            Section {
                link("在目标中打开") { run(.openGoal(goal)) }
                Button("恢复目标为进行中", role: .destructive) { run(.undo(task)) }
            }
        case .orphanGoalTask:
            EmptyView()
        }
    }

    private func infoRow(_ text: String, detail: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(text)
            if let detail, !detail.isEmpty {
                Text(detail)
                    .font(.footnote)
                    .foregroundStyle(Color.textSecondary)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func link(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(title).foregroundStyle(Color.brand)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.textSecondary)
                    .accessibilityHidden(true)
            }
        }
    }

    private func run(_ action: EntrySheetAction) {
        onAction(action)
        dismiss()
    }
}
