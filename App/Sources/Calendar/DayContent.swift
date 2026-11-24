import QingCore
import SwiftUI

/// One day of the completion diary: the ink overview block (date, summary and, today, a
/// button to the task center), then the completed tasks in the order they were done. Future days also list the open tasks due that
/// day (read-only). One page of the calendar's day pager.
struct DayContent: View {
    let day: Date
    let today: Date
    let entries: [TaskItem]
    /// Open tasks due on a future day; always empty for today and past days.
    let planned: [TaskItem]
    let dueOpenCount: Int
    let onOpen: (TaskItem) -> Void
    let onOpenTaskCenter: () -> Void

    private var isToday: Bool { day == today }
    private var isFuture: Bool { day > today }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                OverviewCardRow(card: overview, identifier: "daySummary", action: taskCenterAction, isHeader: true)
                    .padding(.horizontal, 13)
                    .padding(.bottom, 4)
                if !planned.isEmpty {
                    PlannedCard(tasks: planned)
                }
                if !entries.isEmpty {
                    EntryCard(entries: entries, onOpen: onOpen)
                } else if planned.isEmpty {
                    emptyState
                }
            }
            .padding(.bottom, 24)
        }
    }

    private var overview: OverviewCard {
        OverviewCard.calendarDay(
            title: CalendarFormat.dayTitle(day),
            kind: isToday ? .today : (isFuture ? .future : .past),
            completed: entries.count,
            planned: planned.count,
            dueOpen: dueOpenCount
        )
    }

    /// Only today points to its open tasks; the count is already in the block's text.
    private var taskCenterAction: OverviewCardRow.Action? {
        guard isToday && dueOpenCount > 0 else { return nil }
        return OverviewCardRow.Action(
            title: "还有 \(dueOpenCount) 项",
            label: "去任务中心",
            inputLabels: ["还有 \(dueOpenCount) 项", "去任务"],
            identifier: "undoneHint",
            run: onOpenTaskCenter
        )
    }

    /// The headline already says the day is empty; only past and future days add a line.
    @ViewBuilder
    private var emptyState: some View {
        if isFuture {
            EmptyDayView(message: "做完的事会记在这里。")
        } else if !isToday {
            EmptyDayView(message: "休息也是一种安排。")
        }
    }
}

private struct EntryCard: View {
    let entries: [TaskItem]
    let onOpen: (TaskItem) -> Void

    var body: some View {
        let shown = CalendarReview.timeLabelsShown(for: entries.map { $0.completedAt ?? .distantPast })
        VStack(spacing: 8) {
            ForEach(Array(entries.enumerated()), id: \.element.id) { index, task in
                EntryRow(task: task, showsTime: shown[index]) { onOpen(task) }
                    .rowCard()
            }
        }
        .padding(.horizontal, 13)
        .padding(.top, 8)
    }
}

private struct EntryRow: View {
    let task: TaskItem
    let showsTime: Bool
    let action: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let time = task.completedAt.map(CalendarFormat.time) ?? ""
        Button(action: action) {
            Group {
                if dynamicTypeSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: 4) {
                        if showsTime { timeText(time) }
                        HStack(alignment: .firstTextBaseline, spacing: 12) {
                            marker
                            titleBlock
                        }
                    }
                } else {
                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        timeText(showsTime ? time : "")
                            .frame(width: 44, alignment: .leading)
                        marker
                        titleBlock
                    }
                }
            }
            .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
            .padding(.horizontal, 14)
            .padding(.vertical, 6)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([task.title, task.calendarCaption, "\(time) 完成"].compactMap { $0 }.joined(separator: "，"))
        .accessibilityHint("打开详情")
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("calendarEntry")
    }

    private func timeText(_ text: String) -> some View {
        Text(text)
            .font(.footnote.monospacedDigit())
            .foregroundStyle(Color.textSecondary)
    }

    private var marker: some View {
        Group {
            switch CalendarEntryKind(task) {
            case .checkIn(let goal), .goalCompletion(let goal):
                Circle().fill(Color.goal(goal.goalColor))
                    .overlay(Circle().strokeBorder(Color.goalInkSecondary, lineWidth: 1.5))
            case .orphanGoalTask:
                Circle().strokeBorder(Color.goalInkSecondary, lineWidth: 1.5)
            case .task:
                Circle().fill(Color.goalInk)
            }
        }
        .frame(width: 10, height: 10)
        .alignmentGuide(.firstTextBaseline) { $0[.bottom] - 1 }
    }

    private var titleBlock: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(task.title)
                .foregroundStyle(.primary)
            if let caption = task.calendarCaption {
                Text(caption)
                    .font(.caption)
                    .foregroundStyle(Color.textSecondary)
            }
        }
    }
}

/// Open tasks due on a future day. Read-only: they are handled in the Tasks tab.
private struct PlannedCard: View {
    let tasks: [TaskItem]

    var body: some View {
        // The count is in the overview block above.
        VStack(spacing: 8) {
            ForEach(tasks) { task in
                PlannedRow(task: task).rowCard()
            }
        }
        .padding(.horizontal, 13)
        .padding(.top, 8)
    }
}

private struct PlannedRow: View {
    let task: TaskItem

    var body: some View {
        HStack(spacing: 12) {
            Circle()
                .strokeBorder(Color.priority(task.priority), lineWidth: 2)
                .frame(width: 18, height: 18)
            Text(task.title)
                .foregroundStyle(.primary)
            Spacer(minLength: 0)
            if task.priority != .none {
                PriorityTag(priority: task.priority)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .padding(.horizontal, 14)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(task.title)
        .accessibilityValue(task.priority == .none ? "未完成" : "未完成，优先级\(task.priority.title)")
        .accessibilityIdentifier("plannedTask")
    }
}

private struct EmptyDayView: View {
    let message: String

    var body: some View {
        Text(message)
            .font(.subheadline)
            .foregroundStyle(Color.textSecondary)
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.top, 60)
        .padding(.bottom, 16)
        .padding(.horizontal, 30)
        .accessibilityElement(children: .combine)
    }
}

private extension View {
    /// A white row card on the calendar (unify DESIGN.md entry-row).
    func rowCard() -> some View {
        modifier(RowCard())
    }
}

private struct RowCard: ViewModifier {
    @Environment(\.colorSchemeContrast) private var contrast

    func body(content: Content) -> some View {
        content
            .background(Color.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay {
                if contrast == .increased {
                    RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Color.goalInkSecondary, lineWidth: 1)
                }
            }
    }
}
