import QingCore
import SwiftData
import SwiftUI

enum CalendarRoute: Hashable {
    case goal(TaskItem)
}

/// The Calendar tab reviews what was done, one day per page. The week strip on top is
/// the month heat map folded to one week; it unfolds in place to pick another day or
/// month. Days page sideways under the finger. There is no page hierarchy to go back
/// through, so the day pager's horizontal swipe has no conflict with the back gesture.
/// Plain tasks open in the Tasks tab's edit panel; goal entries open the entry sheet
/// (calendar EXPERIENCE.md).
struct CalendarTab: View {
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openTaskCenter) private var openTaskCenter
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(EditPanelPresenter.self) private var editPanel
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
    /// The selected day's lists, held while the edit panel is open so edits do not move
    /// the rows under it; they update once it closes.
    @State private var frozen: (day: Date, entries: [TaskItem], planned: [TaskItem])?
    @AccessibilityFocusState private var titleFocused: Bool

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
                    onSelect: select,
                    onSetOpen: setOpen,
                    onStepWeek: stepWeek
                )
                dayPager(days(in: months), plannedCounts: plannedCounts)
            }
            .pageBackground()
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) { titleControl(months: months) }
                ToolbarItem(placement: .topBarTrailing) {
                    if !isShowingToday {
                        Button("今天", action: goToToday)
                            .accessibilityIdentifier("calendarToday")
                    }
                }
            }
            .navigationDestination(for: CalendarRoute.self) { route in
                switch route {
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
        .onChange(of: editPanel.task?.id) { _, id in
            if id == nil { withAnimation { frozen = nil } }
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
                    let held = frozen?.day == day ? frozen : nil
                    DayContent(
                        day: day,
                        today: today,
                        entries: held?.entries ?? CalendarReview.completed(on: day, from: tasks, calendar: calendar),
                        // Skip the scan for days with nothing planned (most of them).
                        planned: held?.planned ?? (plannedCounts[day] == nil ? [] : CalendarReview.planned(on: day, from: tasks, today: today, calendar: calendar)),
                        dueOpenCount: CalendarReview.dueOpenCount(on: day, from: tasks, calendar: calendar),
                        onOpen: open,
                        onOpenTaskCenter: { openTaskCenter() },
                        onScrollUp: { if isOpen { setOpen(false) } }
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

    /// Tap folds and unfolds. VoiceOver adjusts it to page by week (folded) or month
    /// (unfolded); the month arrows are gone (calendar EXPERIENCE.md, Accessibility Floor).
    private func titleControl(months: [Date]) -> some View {
        let month = isOpen ? (visibleMonth ?? selectedDay) : selectedDay
        let previous = isOpen ? "上个月" : "上一周"
        let next = isOpen ? "下个月" : "下一周"
        return Button { setOpen(!isOpen) } label: {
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
        .accessibilityValue(titleValue(month))
        .accessibilityHint(isOpen ? "收起月历" : "展开月历")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: page(1, in: months)
            case .decrement: page(-1, in: months)
            @unknown default: break
            }
        }
        .accessibilityAction(named: previous) { page(-1, in: months) }
        .accessibilityAction(named: next) { page(1, in: months) }
        .accessibilityScrollAction { edge in
            if edge == .leading { page(1, in: months) } else if edge == .trailing { page(-1, in: months) }
        }
        .accessibilityFocused($titleFocused)
        .accessibilityIdentifier("calendarTitle")
    }

    /// "11月24日至30日，已收起" or "2026年11月，已展开".
    private func titleValue(_ month: Date) -> String {
        if isOpen {
            return "\(calendar.component(.year, from: month))年\(calendar.component(.month, from: month))月，已展开"
        }
        let offset = (calendar.component(.weekday, from: selectedDay) - firstWeekday + 7) % 7
        let start = calendar.date(byAdding: .day, value: -offset, to: selectedDay) ?? selectedDay
        let end = calendar.date(byAdding: .day, value: 6, to: start) ?? start
        let endText = calendar.isDate(start, equalTo: end, toGranularity: .month)
            ? "\(calendar.component(.day, from: end))日"
            : CalendarFormat.shortDate(end)
        return "\(CalendarFormat.shortDate(start))至\(endText)，已收起"
    }

    /// One week while folded, one month while unfolded.
    private func page(_ delta: Int, in months: [Date]) {
        if isOpen {
            let current = visibleMonth ?? selectedDay
            guard let index = months.firstIndex(where: { calendar.isDate($0, equalTo: current, toGranularity: .month) }),
                  months.indices.contains(index + delta) else { return }
            withAnimation(motion(.easeOut(duration: 0.3))) { visibleMonth = months[index + delta] }
        } else {
            stepWeek(delta)
        }
    }

    private func monthTitle(_ month: Date) -> String {
        CalendarFormat.monthTitle(month, now: now)
    }

    // MARK: Selection

    /// Today is selected and in view, so the "今天" button has nothing to do.
    private var isShowingToday: Bool {
        selectedDay == today && (!isOpen || calendar.isDate(visibleMonth ?? today, equalTo: today, toGranularity: .month))
    }

    /// A tapped day. The month stays unfolded, so several days can be looked at in a row.
    private func select(_ day: Date) {
        guard day != selectedDay else { return }
        selectedDay = day
        withAnimation(motion(.easeOut(duration: 0.3))) { visibleDay = day }
        followSelectedMonth()
    }

    /// The folded strip's swipe: the same weekday one week over. Past the ends of the
    /// range it stops at the nearest day in range.
    private func stepWeek(_ delta: Int) {
        guard let target = calendar.date(byAdding: .day, value: 7 * delta, to: selectedDay),
              let first = monthsRange.first, let lastDay = monthsRange.last else { return }
        select(min(max(target, first), lastDay))
    }

    /// First and last day the pager has.
    private var monthsRange: [Date] {
        let months = CalendarReview.monthRange(
            earliest: tasks.lazy.filter { CalendarReview.isRecorded($0) }.compactMap(\.completedAt).min(),
            now: now,
            calendar: calendar
        )
        guard let first = months.first, let last = months.last,
              let end = calendar.dateInterval(of: .month, for: last)?.end,
              let lastDay = calendar.date(byAdding: .day, value: -1, to: end) else { return [] }
        return [first, lastDay]
    }

    /// The grid shows the selected day's month. Folded, it is swapped without animation so
    /// the visible week row does not move; unfolded, it pages over to that month.
    private func followSelectedMonth() {
        let month = calendar.dateInterval(of: .month, for: selectedDay)?.start
        guard month != visibleMonth else { return }
        if isOpen {
            withAnimation(motion(.easeOut(duration: 0.3))) { visibleMonth = month }
        } else {
            var transaction = Transaction()
            transaction.disablesAnimations = true
            withTransaction(transaction) { visibleMonth = month }
        }
    }

    private func setOpen(_ open: Bool) {
        guard open != isOpen else { return }
        withAnimation(motion(.spring(response: 0.38, dampingFraction: 0.86))) { isOpen = open }
        // Folding while browsing another month goes back to the selected day's week.
        if !open { followSelectedMonth() }
    }

    /// Back to today, keeping the strip folded or unfolded. The button hides itself, so
    /// VoiceOver focus moves to the title.
    private func goToToday() {
        now = .now
        select(today)
        if isOpen {
            withAnimation(motion(.easeOut(duration: 0.3))) { visibleMonth = calendar.dateInterval(of: .month, for: today)?.start }
        }
        titleFocused = true
    }

    // MARK: Entries

    /// Plain tasks open in the edit panel; goal entries in the entry sheet, which can undo
    /// a check-in.
    private func open(_ task: TaskItem) {
        guard case .task = CalendarEntryKind(task) else {
            editPanel.sourceFrame = nil
            sheetTask = task
            return
        }
        frozen = (
            selectedDay,
            CalendarReview.completed(on: selectedDay, from: tasks, calendar: calendar),
            selectedDay > today ? CalendarReview.planned(on: selectedDay, from: tasks, today: today, calendar: calendar) : []
        )
        editPanel.open(task, from: .taskCenter, feedback: feedback, onClose: hintAfterEdit)
    }

    /// After the panel closes: where an open task went if its due day changed, with undo.
    /// Completing or reopening already showed its own toast when the checkbox was tapped.
    private func hintAfterEdit(_ task: TaskItem, opened: EditPanelPresenter.Snapshot) {
        // The selected day stays put; the hint says where the task went (calendar D1).
        EditPanelPresenter.showCompletionHint(for: task, opened: opened, shownDay: selectedDay, feedback: feedback)
        guard task.status == .open,
              let message = CalendarLeaveHint.message(from: opened.dueDate, to: task.dueDate, now: .now) else { return }
        feedback.show(message) { task.dueDate = opened.dueDate }
    }

    private func motion(_ animation: Animation) -> Animation {
        reduceMotion ? .easeInOut(duration: 0.2) : animation
    }

    /// Runs what the entry sheet asked for, after it has closed.
    private func runPendingAction() {
        guard let action = pendingAction else { return }
        pendingAction = nil
        switch action {
        case .openGoal(let goal):
            path.append(.goal(goal))
        case .undo(let task):
            feedback.undoGenerated(task, in: context)
        }
    }
}
