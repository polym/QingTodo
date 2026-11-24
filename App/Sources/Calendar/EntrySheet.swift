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
/// single undo for a mistaken completion. Same look as the Ideas action sheet; closed by
/// dragging down (or VoiceOver's escape gesture).
struct EntrySheet: View {
    let task: TaskItem
    let onAction: (EntrySheetAction) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorSchemeContrast) private var contrast
    @AccessibilityFocusState private var titleFocused: Bool
    @State private var contentHeight: CGFloat = 300
    @State private var detent: PresentationDetent = .large

    var body: some View {
        let kind = CalendarEntryKind(task)
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                quote(kind)
                actions(for: kind)
            }
            .padding(.horizontal, 16)
            .padding(.top, 22)
            .padding(.bottom, 12)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height in
                contentHeight = height
                detent = .height(sheetHeight)
            }
        }
        .scrollBounceBehavior(.basedOnSize)
        .presentationDetents([.height(sheetHeight), .large], selection: $detent)
        .presentationDragIndicator(.visible)
        .onAppear { titleFocused = true }
    }

    private var sheetHeight: CGFloat {
        min(contentHeight + 20, (UIScreen.main.bounds.height * 0.9).rounded())
    }

    private func quote(_ kind: CalendarEntryKind) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(task.title)
                .font(.title3.bold())
                .accessibilityAddTraits(.isHeader)
                .accessibilityFocused($titleFocused)
            if let completedAt = task.completedAt {
                infoRow("完成于 \(CalendarFormat.dateTime(completedAt))")
            }
            details(for: kind)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Color.surfaceChip, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    @ViewBuilder
    private func details(for kind: CalendarEntryKind) -> some View {
        switch kind {
        case .task:
            infoRow(task.dueDate.map { "截止 \(CalendarFormat.shortDate($0))" } ?? "没有截止日")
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
            mainButton("在任务中打开") { run(.openTask(task)) }
            undoButton("标记为未完成")
        case .checkIn(let goal):
            mainButton("在目标中打开") { run(.openGoal(goal)) }
            undoButton("撤销这次打卡")
        case .goalCompletion(let goal):
            mainButton("在目标中打开") { run(.openGoal(goal)) }
            undoButton("恢复目标为进行中")
        case .orphanGoalTask:
            EmptyView()
        }
    }

    private func infoRow(_ text: String, detail: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(text)
                .font(.subheadline)
                .foregroundStyle(Color.goalInkSecondary)
            if let detail, !detail.isEmpty {
                Text(detail)
                    .font(.footnote)
                    .foregroundStyle(Color.goalInkSecondary)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func mainButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Text(title)
                Image(systemName: "arrow.right").accessibilityHidden(true)
            }
            .font(.subheadline.weight(.heavy))
            .foregroundStyle(Color.onGoalAction)
            .frame(maxWidth: .infinity, minHeight: 48)
            .background(Color.goalAction, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
    }

    private func undoButton(_ title: String) -> some View {
        Button(role: .destructive) { run(.undo(task)) } label: {
            Text(title)
                .font(.subheadline.weight(.heavy))
                .foregroundStyle(Color.destructiveText)
                .frame(maxWidth: .infinity, minHeight: 48)
                .background(Color.surfaceChip, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay {
                    if contrast == .increased {
                        RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Color.goalInkSecondary, lineWidth: 1)
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func run(_ action: EntrySheetAction) {
        onAction(action)
        dismiss()
    }
}
