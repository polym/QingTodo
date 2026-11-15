import QingCore
import SwiftUI

/// One day of the completion diary: the week strip, a one-line summary and the
/// completed tasks in the order they were done. Future days also list the open tasks
/// due that day (read-only).
struct DayPage: View {
    @Binding var selectedDay: Date
    let tasks: [TaskItem]
    let counts: [Date: Int]
    let plannedCounts: [Date: Int]
    let today: Date
    let firstWeekday: Int
    let feedback: CompletionFeedback
    let onOpen: (TaskItem) -> Void
    let onToday: () -> Void

    @Environment(\.openTaskCenter) private var openTaskCenter
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// +1 when moving to a later day, -1 to an earlier one.
    @State private var direction = 1

    private var calendar: Calendar { .current }

    var body: some View {
        VStack(spacing: 0) {
            WeekStrip(selectedDay: selectedDay, counts: counts, plannedCounts: plannedCounts, today: today, firstWeekday: firstWeekday, onSelect: select)
            ZStack(alignment: .top) {
                DayContent(
                    day: selectedDay,
                    today: today,
                    entries: CalendarReview.completed(on: selectedDay, from: tasks, calendar: calendar),
                    planned: CalendarReview.planned(on: selectedDay, from: tasks, today: today, calendar: calendar),
                    dueOpenCount: CalendarReview.dueOpenCount(on: selectedDay, from: tasks, calendar: calendar),
                    onOpen: onOpen,
                    onOpenTaskCenter: { openTaskCenter() }
                )
                .id(selectedDay)
                .transition(pageTransition)
            }
            .frame(maxHeight: .infinity, alignment: .top)
            .clipped()
        }
        .pageBackground()
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("今天", action: onToday)
                    .accessibilityIdentifier("calendarToday")
            }
        }
        .accessibilityAction(named: "撤销") {
            if feedback.canUndo { feedback.undo() }
        }
    }

    private var pageTransition: AnyTransition {
        guard !reduceMotion else { return .opacity }
        return .asymmetric(
            insertion: .offset(x: CGFloat(40 * direction)).combined(with: .opacity),
            removal: .offset(x: CGFloat(-40 * direction)).combined(with: .opacity)
        )
    }

    private func select(_ day: Date) {
        let day = calendar.startOfDay(for: day)
        guard day != selectedDay else { return }
        direction = day > selectedDay ? 1 : -1
        withAnimation(reduceMotion ? .easeInOut(duration: 0.2) : .easeOut(duration: 0.32)) {
            selectedDay = day
        }
    }
}

private struct DayContent: View {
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
                DayHeader(day: day, isToday: isToday, entries: entries)
                if !planned.isEmpty {
                    PlannedCard(tasks: planned)
                }
                if !entries.isEmpty {
                    EntryCard(entries: entries, onOpen: onOpen)
                } else if planned.isEmpty {
                    emptyState
                }
                hint
            }
            .padding(.bottom, 24)
        }
    }

    @ViewBuilder
    private var emptyState: some View {
        if isFuture {
            EmptyDayView(title: "这一天还没到", message: "做完的事会记在这里。")
        } else if isToday {
            EmptyDayView(title: "今天还没有完成记录", message: nil)
        } else {
            EmptyDayView(title: "这一天没有完成记录", message: "休息也是一种安排。")
        }
    }

    /// Only today points to its open tasks; past days show what was done, and future
    /// days list their open tasks above.
    @ViewBuilder
    private var hint: some View {
        if isToday && dueOpenCount > 0 {
            UndoneHint(text: "今天截止的还有 \(dueOpenCount) 项没做完", action: onOpenTaskCenter)
        }
    }
}

private struct DayHeader: View {
    let day: Date
    let isToday: Bool
    let entries: [TaskItem]

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            let layout = dynamicTypeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
                : AnyLayout(HStackLayout(spacing: 8))
            layout {
                Text(CalendarFormat.dayTitle(day))
                    .font(.title2.bold())
                    .accessibilityAddTraits(.isHeader)
                if isToday {
                    Text("今天")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Color.todayTagText)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(RoundedRectangle(cornerRadius: 6).fill(Color.brandTint))
                        .accessibilityHidden(true)
                }
            }
            if !entries.isEmpty {
                let summary = CalendarFormat.summary(CalendarReview.summary(entries) { $0.summaryGroup })
                (Text("完成了 ") + Text("\(entries.count)").bold().foregroundColor(.brand) + Text(" 件事：\(summary.text)"))
                    .font(.subheadline)
                    .accessibilityLabel("完成了 \(entries.count) 件事，\(summary.spoken)")
                    .accessibilityIdentifier("daySummary")
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 14)
        .padding(.bottom, 12)
    }
}

private struct EntryCard: View {
    let entries: [TaskItem]
    let onOpen: (TaskItem) -> Void

    var body: some View {
        let shown = CalendarReview.timeLabelsShown(for: entries.map { $0.completedAt ?? .distantPast })
        VStack(spacing: 0) {
            ForEach(Array(entries.enumerated()), id: \.element.id) { index, task in
                if index > 0 {
                    Divider().padding(.leading, 70)
                }
                EntryRow(task: task, showsTime: shown[index]) { onOpen(task) }
            }
        }
        .background(RoundedRectangle(cornerRadius: 12).fill(Color(.secondarySystemGroupedBackground)))
        .padding(.horizontal, 16)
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
        .accessibilityLabel("\(task.title)，\(task.calendarCaption)，\(time) 完成")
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
            if task.isGoalEntry {
                Circle().strokeBorder(Color.brand, lineWidth: 2)
            } else {
                Circle().fill(Color.brand)
            }
        }
        .frame(width: 8, height: 8)
        .alignmentGuide(.firstTextBaseline) { $0[.bottom] - 1 }
    }

    private var titleBlock: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(task.title)
                .foregroundStyle(.primary)
            Text(task.calendarCaption)
                .font(.caption)
                .foregroundStyle(Color.textSecondary)
        }
    }
}

/// Open tasks due on a future day. Read-only: they are handled in the Tasks tab.
private struct PlannedCard: View {
    let tasks: [TaskItem]

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("已安排 \(tasks.count) 项")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Color.textSecondary)
                .padding(.horizontal, 20)
                .accessibilityAddTraits(.isHeader)
            VStack(spacing: 0) {
                ForEach(Array(tasks.enumerated()), id: \.element.id) { index, task in
                    if index > 0 {
                        Divider().padding(.leading, 40)
                    }
                    PlannedRow(task: task)
                }
            }
            .background(RoundedRectangle(cornerRadius: 12).fill(Color(.secondarySystemGroupedBackground)))
            .padding(.horizontal, 16)
        }
        .padding(.bottom, 12)
    }
}

private struct PlannedRow: View {
    let task: TaskItem

    var body: some View {
        HStack(spacing: 12) {
            Circle()
                .strokeBorder(priorityColor, lineWidth: 1.5)
                .frame(width: 14, height: 14)
            Text(task.title)
                .foregroundStyle(.primary)
            Spacer(minLength: 0)
            if task.priority != .none {
                Text(task.priority.title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(priorityColor)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .padding(.horizontal, 14)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(task.title)
        .accessibilityValue(task.priority == .none ? "未完成" : "未完成，优先级\(task.priority.title)")
        .accessibilityIdentifier("plannedTask")
    }

    private var priorityColor: Color {
        switch task.priority {
        case .none: Color.textSecondary
        case .low: .blue
        case .medium: .orange
        case .high: .red
        }
    }
}

private struct UndoneHint: View {
    let text: String
    let action: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        Button(action: action) {
            let layout = dynamicTypeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
                : AnyLayout(HStackLayout())
            layout {
                Text(text).foregroundStyle(Color.textSecondary)
                if !dynamicTypeSize.isAccessibilitySize { Spacer(minLength: 8) }
                Text("去任务 ›").foregroundStyle(Color.brand)
            }
            .font(.footnote)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .padding(.horizontal, 20)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.top, 4)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(text)，去任务")
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("undoneHint")
    }
}

private struct EmptyDayView: View {
    let title: String
    let message: String?

    var body: some View {
        VStack(spacing: 6) {
            Text(title).font(.headline)
            if let message {
                Text(message)
                    .font(.subheadline)
                    .foregroundStyle(Color.textSecondary)
            }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.top, 80)
        .padding(.bottom, 16)
        .padding(.horizontal, 30)
        .accessibilityElement(children: .combine)
    }
}
