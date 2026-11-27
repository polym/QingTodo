import QingCore
import SwiftUI

/// One day of the completion diary: the overview block (date, summary and, when tasks due
/// that day are still open, a button to the task center), then the completed tasks in
/// the order they were done. Future days also list the open tasks due that day. Rows open
/// in the edit panel or the entry sheet. One page of the calendar's day pager.
struct DayContent: View {
    let day: Date
    let today: Date
    let entries: [TaskItem]
    /// Open tasks due on a future day; always empty for today and past days.
    let planned: [TaskItem]
    let dueOpenCount: Int
    let onOpen: (TaskItem) -> Void
    let onOpenTaskCenter: () -> Void
    /// The list was pulled up past a little way; the calendar folds its month.
    let onScrollUp: () -> Void

    /// The list's last scroll position, so only an upward scroll folds the month.
    @State private var lastScrollY: CGFloat = 0

    private var isToday: Bool { day == today }
    private var isFuture: Bool { day > today }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                OverviewCardRow(card: overview, identifier: "daySummary", action: taskCenterAction, isHeader: true)
                    .padding(.horizontal, 13)
                    .padding(.bottom, 4)
                if !planned.isEmpty {
                    PlannedCard(tasks: planned, onOpen: onOpen)
                }
                if !entries.isEmpty {
                    EntryCard(entries: entries, onOpen: onOpen)
                } else if planned.isEmpty {
                    emptyState
                }
            }
            .padding(.bottom, 24)
            .background(GeometryReader { proxy in
                Color.clear.onChange(of: proxy.frame(in: .named("dayScroll")).minY) { _, y in
                    if y < -24 && y < lastScrollY { onScrollUp() }
                    lastScrollY = y
                }
            })
        }
        .coordinateSpace(name: "dayScroll")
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

    /// Today and past days point to the tasks still open that were due then; the count is
    /// already in the block's text.
    private var taskCenterAction: OverviewCardRow.Action? {
        guard !isFuture && dueOpenCount > 0 else { return nil }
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
        } else if !isToday && dueOpenCount == 0 {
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
                    .dimmedWhileEditing(task.id)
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
    @Environment(EditPanelPresenter.self) private var editPanel
    @State private var frame: CGRect = .zero

    var body: some View {
        let time = task.completedAt.map(CalendarFormat.time) ?? ""
        Button {
            editPanel.sourceFrame = frame
            action()
        } label: {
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
        .trackingPanelSource($frame)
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

/// Open tasks due on a future day. Each opens in the edit panel.
private struct PlannedCard: View {
    let tasks: [TaskItem]
    let onOpen: (TaskItem) -> Void

    var body: some View {
        // The count is in the overview block above.
        VStack(spacing: 8) {
            ForEach(tasks) { task in
                PlannedRow(task: task) { onOpen(task) }.rowCard().dimmedWhileEditing(task.id)
            }
        }
        .padding(.horizontal, 13)
        .padding(.top, 8)
    }
}

private struct PlannedRow: View {
    let task: TaskItem
    let action: () -> Void

    @Environment(EditPanelPresenter.self) private var editPanel
    @State private var frame: CGRect = .zero

    var body: some View {
        Button {
            editPanel.sourceFrame = frame
            action()
        } label: {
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
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(task.title)
        .accessibilityValue(task.priority == .none ? "未完成" : "未完成，优先级\(task.priority.title)")
        .accessibilityHint("打开详情")
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("plannedTask")
        .trackingPanelSource($frame)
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
    /// A paper row card on the calendar (palette DESIGN.md paper-card).
    func rowCard() -> some View {
        paperCard(cornerRadius: 16)
    }

    /// Keeps the row's on-screen frame for the edit panel to grow out of.
    func trackingPanelSource(_ frame: Binding<CGRect>) -> some View {
        background(GeometryReader { proxy in
            Color.clear
                .onAppear { frame.wrappedValue = proxy.frame(in: .global) }
                .onChange(of: proxy.frame(in: .global)) { _, new in frame.wrappedValue = new }
        })
    }

    /// The whole card stays behind at 15% while the panel shows its task (same as task cards).
    func dimmedWhileEditing(_ taskID: UUID) -> some View {
        modifier(DimmedWhileEditing(taskID: taskID))
    }
}

private struct DimmedWhileEditing: ViewModifier {
    let taskID: UUID
    @Environment(EditPanelPresenter.self) private var editPanel

    func body(content: Content) -> some View {
        content.opacity(editPanel.task?.id == taskID ? 0.15 : 1)
    }
}
