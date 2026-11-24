import QingCore
import SwiftData
import SwiftUI

enum CalendarRoute: Hashable {
    case task(TaskItem)
    case goal(TaskItem)
}

/// The Calendar tab reviews what was done, one day per page. The week strip on top is
/// the month heat map folded to one week; it unfolds in place to pick another day or
/// month. Days page sideways under the finger. There is no page hierarchy to go back
/// through, so the day pager's horizontal swipe has no conflict with the back gesture.
struct CalendarTab: View {
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openTaskCenter) private var openTaskCenter
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Query(filter: #Predicate<TaskItem> { $0.deletedAt == nil })
    private var tasks: [TaskItem]

    /// 1 = Sunday, 2 = Monday. Shared with the Settings page.
    @AppStorage("firstWeekday") private var firstWeekday = 2

    @State private var path: [CalendarRoute] = []
    @State private var now = Date.now
    @State private var selectedDay = Calendar.current.startOfDay(for: .now)
    /// Page shown by the day pager; follows `selectedDay` and drives it when swiped.
    @State private var visibleDay: Date? = Calendar.current.startOfDay(for: .now)
    /// Month shown by the unfolded calendar.
    @State private var visibleMonth: Date? = Calendar.current.dateInterval(of: .month, for: .now)?.start
    @State private var isOpen = false
    @State private var feedback = CompletionFeedback()
    @State private var sheetTask: TaskItem?
    @State private var pendingAction: EntrySheetAction?

    private var calendar: Calendar { .current }
    private var today: Date { calendar.startOfDay(for: now) }

    var body: some View {
        let counts = CalendarReview.counts(from: tasks, calendar: calendar)
        let plannedCounts = CalendarReview.plannedCounts(from: tasks, today: today, calendar: calendar)
        let months = CalendarReview.monthRange(
            earliest: tasks.lazy.filter { CalendarReview.isRecorded($0) }.compactMap(\.completedAt).min(),
            now: now,
            calendar: calendar
        )
        NavigationStack(path: $path) {
            VStack(spacing: 0) {
                FoldingCalendar(
                    months: months,
                    selectedDay: selectedDay,
                    visibleMonth: $visibleMonth,
                    isOpen: isOpen,
                    counts: counts,
                    plannedCounts: plannedCounts,
                    today: today,
                    firstWeekday: firstWeekday,
                    onSelect: tap,
                    onSetOpen: setOpen
                )
                dayPager(days(in: months), plannedCounts: plannedCounts)
            }
            .pageBackground()
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) { titleControl(months: months) }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("今天", action: goToToday)
                        .accessibilityIdentifier("calendarToday")
                }
            }
            .navigationDestination(for: CalendarRoute.self) { route in
                switch route {
                case .task(let task):
                    TaskDetailView(task: task)
                case .goal(let goal):
                    GoalDetailView(goal: goal) { feedback.delete(goal: $0, in: context) }
                }
            }
            .accessibilityAction(named: "撤销") {
                if feedback.canUndo { feedback.undo() }
            }
        }
        .modifier(UndoToastOverlay(feedback: feedback))
        .sheet(item: $sheetTask, onDismiss: runPendingAction) { task in
            EntrySheet(task: task) { pendingAction = $0 }
        }
        .onChange(of: visibleDay) { _, day in
            guard let day, day != selectedDay else { return }
            selectedDay = day
            followSelectedMonth()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { now = .now }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
            now = .now
        }
    }

    // MARK: Day pager

    private func dayPager(_ days: [Date], plannedCounts: [Date: Int]) -> some View {
        ScrollView(.horizontal) {
            LazyHStack(spacing: 0) {
                ForEach(days, id: \.self) { day in
                    DayContent(
                        day: day,
                        today: today,
                        entries: CalendarReview.completed(on: day, from: tasks, calendar: calendar),
                        // Skip the scan for days with nothing planned (most of them).
                        planned: plannedCounts[day] == nil ? [] : CalendarReview.planned(on: day, from: tasks, today: today, calendar: calendar),
                        dueOpenCount: CalendarReview.dueOpenCount(on: day, from: tasks, calendar: calendar),
                        onOpen: { sheetTask = $0 },
                        onOpenTaskCenter: { openTaskCenter() }
                    )
                    .containerRelativeFrame(.horizontal)
                }
            }
            .scrollTargetLayout()
        }
        .scrollTargetBehavior(.paging)
        .scrollPosition(id: $visibleDay)
        .scrollIndicators(.hidden)
    }

    private func days(in months: [Date]) -> [Date] {
        guard let first = months.first, let last = months.last,
              let end = calendar.dateInterval(of: .month, for: last)?.end else { return [selectedDay] }
        var days: [Date] = []
        var day = first
        while day < end {
            days.append(day)
            guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { break }
            day = next
        }
        return days
    }

    // MARK: Title

    private func titleControl(months: [Date]) -> some View {
        let month = isOpen ? (visibleMonth ?? selectedDay) : selectedDay
        let index = months.firstIndex { calendar.isDate($0, equalTo: month, toGranularity: .month) }
        return HStack(spacing: 4) {
            if isOpen {
                monthArrow("chevron.left", label: "上个月", target: index.flatMap { $0 > 0 ? months[$0 - 1] : nil })
            }
            Button { setOpen(!isOpen) } label: {
                HStack(spacing: 4) {
                    Text(monthTitle(month)).font(.headline)
                    Image(systemName: "chevron.down")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(Color.goalInk)
                        .rotationEffect(.degrees(isOpen ? 180 : 0))
                }
                .foregroundStyle(.primary)
            }
            .accessibilityLabel(monthTitle(month))
            .accessibilityHint(isOpen ? "收起月历" : "展开月历")
            .accessibilityIdentifier("calendarTitle")
            if isOpen {
                monthArrow("chevron.right", label: "下个月", target: index.flatMap { $0 + 1 < months.count ? months[$0 + 1] : nil })
            }
        }
    }

    private func monthArrow(_ symbol: String, label: String, target: Date?) -> some View {
        Button {
            guard let target else { return }
            withAnimation(motion(.easeOut(duration: 0.3))) { visibleMonth = target }
        } label: {
            Image(systemName: symbol)
                .font(.body.weight(.semibold))
                .frame(width: 44, height: 44)
        }
        .disabled(target == nil)
        .opacity(target == nil ? 0.3 : 1)
        .accessibilityLabel(label)
    }

    private func monthTitle(_ month: Date) -> String {
        CalendarFormat.monthTitle(month, now: now)
    }

    // MARK: Selection

    /// A tapped day in the strip. Picking a day in the unfolded month folds it back.
    private func tap(_ day: Date) {
        select(day)
        guard isOpen else { return }
        Task {
            try? await Task.sleep(for: .milliseconds(220))
            setOpen(false)
        }
    }

    private func select(_ day: Date) {
        guard day != selectedDay else { return }
        selectedDay = day
        withAnimation(motion(.easeOut(duration: 0.3))) { visibleDay = day }
        followSelectedMonth()
    }

    /// While folded, the grid behind the strip is the selected day's month, swapped
    /// without animation so the visible week row does not move.
    private func followSelectedMonth() {
        guard !isOpen else { return }
        let month = calendar.dateInterval(of: .month, for: selectedDay)?.start
        guard month != visibleMonth else { return }
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) { visibleMonth = month }
    }

    private func setOpen(_ open: Bool) {
        guard open != isOpen else { return }
        if !open {
            // Folding while browsing another month goes back to the selected day's week.
            withAnimation(motion(.spring(response: 0.38, dampingFraction: 0.86))) { isOpen = false }
            followSelectedMonth()
        } else {
            withAnimation(motion(.spring(response: 0.38, dampingFraction: 0.86))) { isOpen = true }
        }
    }

    private func goToToday() {
        now = .now
        select(today)
        setOpen(false)
    }

    private func motion(_ animation: Animation) -> Animation {
        reduceMotion ? .easeInOut(duration: 0.2) : animation
    }

    /// Runs what the entry sheet asked for, after it has closed.
    private func runPendingAction() {
        guard let action = pendingAction else { return }
        pendingAction = nil
        switch action {
        case .openTask(let task):
            path.append(.task(task))
        case .openGoal(let goal):
            path.append(.goal(goal))
        case .undo(let task):
            if case .task = CalendarEntryKind(task) {
                feedback.reopen(task)
            } else {
                feedback.undoGenerated(task, in: context)
            }
        }
    }
}
