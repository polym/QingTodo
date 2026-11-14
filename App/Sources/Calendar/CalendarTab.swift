import QingCore
import SwiftData
import SwiftUI

/// Month view with due-date markers, plus the selected day's tasks.
struct CalendarTab: View {
    @Environment(\.modelContext) private var context
    @Query(filter: #Predicate<TaskItem> { $0.deletedAt == nil })
    private var tasks: [TaskItem]
    @Query(filter: #Predicate<TaskList> { $0.kindRaw == "inbox" && $0.deletedAt == nil })
    private var inboxes: [TaskList]

    /// 1 = Sunday, 2 = Monday. Shared with the Settings page.
    @AppStorage("firstWeekday") private var firstWeekday = 2

    @State private var month = Calendar.current.startOfDay(for: .now)
    @State private var selectedDay = Calendar.current.startOfDay(for: .now)
    @State private var feedback = CompletionFeedback()
    @State private var isQuickAddPresented = false
    @State private var isCompletedExpanded = false
    @State private var detailTask: TaskItem?
    @State private var detailGoal: TaskItem?
    @State private var dateTarget: TaskItem?
    @FocusState private var subtaskFocus: UUID?

    private var calendar: Calendar { .current }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                monthGrid
                    .padding(.horizontal, 12)
                    .gesture(monthSwipe)
                Divider().padding(.top, 8)
                dayList
            }
            .navigationTitle(Text(month, format: .dateTime.year().month(.wide)))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItemGroup(placement: .topBarLeading) {
                    Button { shiftMonth(-1) } label: { Image(systemName: "chevron.left") }
                        .accessibilityLabel("上个月")
                    Button { shiftMonth(1) } label: { Image(systemName: "chevron.right") }
                        .accessibilityLabel("下个月")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("今天") { goToToday() }
                        .accessibilityIdentifier("calendarToday")
                }
            }
            .overlay(alignment: .bottomTrailing) {
                AddButton { isQuickAddPresented = true }
                    .padding(20)
            }
            .modifier(UndoToastOverlay(feedback: feedback))
            .sheet(isPresented: $isQuickAddPresented) {
                QuickAddSheet { title in
                    guard let inbox = inboxes.first else { return }
                    TaskStore.addTask(titled: title, to: inbox, in: context, dueDate: selectedDay)
                }
            }
            .navigationDestination(item: $detailTask) { task in
                TaskDetailView(task: task)
            }
            .navigationDestination(item: $detailGoal) { goal in
                GoalDetailView(goal: goal) { feedback.delete(goal: $0, in: context) }
            }
            .quickDateDialog(for: $dateTarget)
        }
    }

    // MARK: Month grid

    private var monthGrid: some View {
        let cells = CalendarMonth.grid(containing: month, firstWeekday: firstWeekday, calendar: calendar)
        let markers = CalendarDay.markers(in: cells.compactMap { $0 }, tasks: tasks, now: .now, calendar: calendar)
        let columns = Array(repeating: GridItem(.flexible(), spacing: 0), count: 7)

        return VStack(spacing: 4) {
            LazyVGrid(columns: columns, spacing: 0) {
                ForEach(Array(CalendarMonth.weekdaySymbols(firstWeekday: firstWeekday, calendar: calendar).enumerated()), id: \.offset) { _, symbol in
                    Text(symbol)
                        .font(.caption)
                        .foregroundStyle(Color.textSecondary)
                        .frame(maxWidth: .infinity)
                        .accessibilityHidden(true)
                }
            }
            LazyVGrid(columns: columns, spacing: 4) {
                ForEach(Array(cells.enumerated()), id: \.offset) { _, day in
                    if let day {
                        DayCell(
                            day: day,
                            marker: markers[day] ?? .none,
                            isSelected: calendar.isDate(day, inSameDayAs: selectedDay),
                            isToday: calendar.isDateInToday(day)
                        ) {
                            selectedDay = day
                        }
                    } else {
                        Color.clear.frame(height: 44)
                    }
                }
            }
        }
        .padding(.top, 8)
    }

    private var monthSwipe: some Gesture {
        DragGesture(minimumDistance: 30).onEnded { value in
            guard abs(value.translation.width) > abs(value.translation.height) else { return }
            shiftMonth(value.translation.width < 0 ? 1 : -1)
        }
    }

    private func shiftMonth(_ delta: Int) {
        guard let next = CalendarMonth.month(byAdding: delta, to: month, calendar: calendar) else { return }
        withAnimation(.easeOut(duration: 0.2)) {
            month = next
            selectedDay = next
        }
    }

    private func goToToday() {
        let today = calendar.startOfDay(for: .now)
        withAnimation(.easeOut(duration: 0.2)) {
            month = today
            selectedDay = today
        }
    }

    // MARK: Selected day

    private var dayList: some View {
        // Keep just-completed tasks in the open group while their animation plays.
        let dayTasks = CalendarDay.tasks(on: selectedDay, from: tasks, calendar: calendar)
        let fading = dayTasks.completed.filter { feedback.fadingIDs.contains($0.id) }
        let open = (dayTasks.open + fading).sorted { $0.sortOrder < $1.sortOrder }
        let completed = dayTasks.completed.filter { !feedback.fadingIDs.contains($0.id) }

        return Group {
            if open.isEmpty && completed.isEmpty {
                ContentUnavailableView {
                    Label {
                        Text(selectedDay, format: .dateTime.month().day())
                    } icon: {
                        Image(systemName: "calendar")
                    }
                } description: {
                    Text("这一天没有任务，轻点 + 添加")
                }
            } else {
                List {
                    Section {
                        ForEach(open) { task in
                            ExpandableTaskRows(
                                task: task,
                                listName: task.list?.name,
                                feedback: feedback,
                                focus: $subtaskFocus,
                                onOpen: { detailTask = task },
                                onSetDate: { dateTarget = task }
                            )
                        }
                    } header: {
                        Text(selectedDay, format: .dateTime.month().day().weekday(.wide))
                    }
                    if !completed.isEmpty {
                        Section(isExpanded: $isCompletedExpanded) {
                            ForEach(completed) { task in
                                if task.isGenerated {
                                    TaskRow(task: task, onToggle: { feedback.undoGenerated(task, in: context) }, onOpen: { openGoal(of: task) })
                                        .generatedTaskSwipeActions(task, feedback: feedback, context: context)
                                } else {
                                    TaskRow(task: task, listName: task.list?.name, onToggle: { withAnimation { task.reopen() } }, onOpen: { detailTask = task })
                                        .taskSwipeActions(task) { dateTarget = task }
                                }
                            }
                        } header: {
                            Text("已完成 \(completed.count)")
                        }
                    }
                }
                .listStyle(.sidebar)
            }
        }
    }

    /// Generated tasks are read-only: they open the goal they came from.
    private func openGoal(of task: TaskItem) {
        if let goal = TaskStore.sourceGoal(of: task) {
            detailGoal = goal
        }
    }
}

private struct DayCell: View {
    let day: Date
    let marker: DayMarker
    let isSelected: Bool
    let isToday: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(spacing: 3) {
                Text(day, format: .dateTime.day())
                    .font(.body.monospacedDigit())
                    .fontWeight(isToday ? .bold : .regular)
                    .foregroundStyle(isSelected ? Color.white : (isToday ? Color.accentColor : Color.primary))
                    .frame(width: 32, height: 32)
                    .background(Circle().fill(isSelected ? Color.accentColor : .clear))
                Circle()
                    .fill(dotColor)
                    .frame(width: 5, height: 5)
                    .opacity(marker == .none ? 0 : 1)
            }
            .frame(maxWidth: .infinity, minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(day, format: .dateTime.month().day().weekday(.wide)))
        .accessibilityValue(accessibilityValue)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var dotColor: Color {
        marker == .overdue ? .red : .secondary
    }

    private var accessibilityValue: String {
        switch marker {
        case .none: ""
        case .normal: "有任务"
        case .overdue: "有逾期任务"
        }
    }
}
