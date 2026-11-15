import QingCore
import SwiftData
import SwiftUI

enum CalendarRoute: Hashable {
    case day
    case task(TaskItem)
    case goal(TaskItem)
}

/// The Calendar tab reviews what was done: a month heat map at the root and, on top of
/// it, one page per day listing what was completed (see the calendar review spec).
struct CalendarTab: View {
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase
    @Query(filter: #Predicate<TaskItem> { $0.deletedAt == nil })
    private var tasks: [TaskItem]

    /// 1 = Sunday, 2 = Monday. Shared with the Settings page.
    @AppStorage("firstWeekday") private var firstWeekday = 2

    /// A cold launch opens today's page on top of the month view.
    @State private var path: [CalendarRoute] = [.day]
    @State private var selectedDay = Calendar.current.startOfDay(for: .now)
    @State private var now = Date.now
    @State private var visibleYear = Calendar.current.component(.year, from: .now)
    @State private var feedback = CompletionFeedback()
    @State private var sheetTask: TaskItem?
    @State private var pendingAction: EntrySheetAction?

    private var calendar: Calendar { .current }
    private var today: Date { calendar.startOfDay(for: now) }

    var body: some View {
        let counts = CalendarReview.counts(from: tasks, calendar: calendar)
        let plannedCounts = CalendarReview.plannedCounts(from: tasks, today: today, calendar: calendar)
        NavigationStack(path: $path) {
            MonthView(
                counts: counts,
                plannedCounts: plannedCounts,
                earliest: tasks.lazy.filter { CalendarReview.isRecorded($0) }.compactMap(\.completedAt).min(),
                today: today,
                selectedDay: selectedDay,
                firstWeekday: firstWeekday,
                visibleYear: $visibleYear,
                onSelect: { day in
                    selectedDay = day
                    path = [.day]
                },
                onToday: goToToday
            )
            // While a day is pushed this title is what its back button shows ("‹ 11月").
            .navigationTitle(path.isEmpty ? "\(visibleYear)年" : CalendarFormat.monthName(selectedDay))
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(for: CalendarRoute.self) { route in
                switch route {
                case .day:
                    DayPage(
                        selectedDay: $selectedDay,
                        tasks: tasks,
                        counts: counts,
                        plannedCounts: plannedCounts,
                        today: today,
                        firstWeekday: firstWeekday,
                        feedback: feedback,
                        onOpen: { sheetTask = $0 },
                        onToday: goToToday
                    )
                    .navigationBarTitleDisplayMode(.inline)
                case .task(let task):
                    TaskDetailView(task: task)
                case .goal(let goal):
                    GoalDetailView(goal: goal) { feedback.delete(goal: $0, in: context) }
                }
            }
        }
        .modifier(UndoToastOverlay(feedback: feedback))
        .sheet(item: $sheetTask, onDismiss: runPendingAction) { task in
            EntrySheet(task: task) { pendingAction = $0 }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { now = .now }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
            now = .now
        }
    }

    private func goToToday() {
        now = .now
        withAnimation(.easeOut(duration: 0.32)) { selectedDay = today }
        if path != [.day] { path = [.day] }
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

/// Continuous months of heat cells. Only for jumping to a day; it has no selection.
private struct MonthView: View {
    let counts: [Date: Int]
    let plannedCounts: [Date: Int]
    let earliest: Date?
    let today: Date
    let selectedDay: Date
    let firstWeekday: Int
    @Binding var visibleYear: Int
    let onSelect: (Date) -> Void
    let onToday: () -> Void

    @State private var visibleMonths: Set<Date> = []

    private var calendar: Calendar { .current }

    var body: some View {
        let months = CalendarReview.monthRange(earliest: earliest, now: today, calendar: calendar)
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 20) {
                    ForEach(months, id: \.self) { month in
                        MonthSection(month: month, counts: counts, plannedCounts: plannedCounts, today: today, firstWeekday: firstWeekday, onSelect: onSelect)
                            .id(month)
                            .onAppear { setVisible(month, true) }
                            .onDisappear { setVisible(month, false) }
                    }
                }
                .padding(.bottom, 24)
            }
            // Pinned above the months so it stays visible after scrolling to a month.
            .safeAreaInset(edge: .top, spacing: 0) {
                HeatLegend()
                    .padding(.bottom, 6)
                    .background(Color.stripBackground)
            }
            .onAppear {
                if let month = calendar.dateInterval(of: .month, for: selectedDay)?.start {
                    proxy.scrollTo(month, anchor: .top)
                }
            }
        }
        .pageBackground()
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("今天", action: onToday)
                    .accessibilityIdentifier("calendarToday")
            }
        }
    }

    private func setVisible(_ month: Date, _ visible: Bool) {
        if visible { visibleMonths.insert(month) } else { visibleMonths.remove(month) }
        if let first = visibleMonths.min() {
            visibleYear = calendar.component(.year, from: first)
        }
    }
}

private struct MonthSection: View {
    let month: Date
    let counts: [Date: Int]
    let plannedCounts: [Date: Int]
    let today: Date
    let firstWeekday: Int
    let onSelect: (Date) -> Void

    private var calendar: Calendar { .current }

    var body: some View {
        let cells = CalendarMonth.grid(containing: month, firstWeekday: firstWeekday, calendar: calendar)
        let columns = Array(repeating: GridItem(.flexible(), spacing: 0), count: 7)
        VStack(alignment: .leading, spacing: 8) {
            header
            LazyVGrid(columns: columns, spacing: 0) {
                // Indexed: very short symbols repeat (T, S), so they cannot be their own ids.
                ForEach(Array(CalendarMonth.weekdaySymbols(firstWeekday: firstWeekday, calendar: calendar).enumerated()), id: \.offset) { _, symbol in
                    Text(symbol)
                        .font(.caption2)
                        .foregroundStyle(Color.textSecondary)
                        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                        .frame(maxWidth: .infinity)
                        .accessibilityHidden(true)
                }
            }
            LazyVGrid(columns: columns, spacing: 0) {
                ForEach(Array(cells.enumerated()), id: \.offset) { _, day in
                    if let day {
                        cell(day)
                    } else {
                        Color.clear.frame(height: 48).accessibilityHidden(true)
                    }
                }
            }
        }
        .padding(.horizontal, 14)
    }

    private var header: some View {
        let summary = monthSummary
        return HStack(alignment: .firstTextBaseline) {
            Text(month, format: .dateTime.month(.wide))
                .font(.title2.bold())
            Spacer()
            if let summary {
                Text(summary)
                    .font(.footnote)
                    .foregroundStyle(Color.textSecondary)
            }
        }
        .padding(.horizontal, 6)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(month.formatted(.dateTime.year().month(.wide)) + (summary.map { "，\($0)" } ?? ""))
        .accessibilityAddTraits(.isHeader)
    }

    /// Nil for months that have not started yet.
    private var monthSummary: String? {
        guard let interval = calendar.dateInterval(of: .month, for: month), interval.start <= today else { return nil }
        let inMonth = counts.filter { interval.contains($0.key) }
        let total = inMonth.values.reduce(0, +)
        return total == 0 ? "这个月没有完成记录" : "完成 \(total) 件事 · \(inMonth.count) 天有记录"
    }

    private func cell(_ day: Date) -> some View {
        let count = counts[day] ?? 0
        let planned = plannedCounts[day] ?? 0
        let isFuture = day > today
        let isToday = day == today
        return Button { onSelect(day) } label: {
            VStack(spacing: 2) {
                HeatCell(day: day, count: count, isFuture: isFuture, plannedCount: planned, size: 40)
                TodayDot(visible: isToday)
            }
            .frame(maxWidth: .infinity, minHeight: 48)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(DayAccessibility.label(day, isToday: isToday))
        .accessibilityValue(DayAccessibility.value(count: count, isFuture: isFuture, plannedCount: planned))
        .accessibilityHint("打开这一天")
        .accessibilityShowsLargeContentViewer {
            Text(DayAccessibility.largeContent(day, count: count, isFuture: isFuture, plannedCount: planned))
        }
        .accessibilityIdentifier("monthDay")
    }
}

private struct HeatLegend: View {
    var body: some View {
        HStack(spacing: 3) {
            Spacer()
            Text("少")
            ForEach([HeatLevel.low, .medium, .high, .top], id: \.self) { level in
                RoundedRectangle(cornerRadius: 3)
                    .fill(Color.heatFill(level))
                    .overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(level == .low ? Color.heatLowStroke : .clear, lineWidth: 0.5))
                    .frame(width: 11, height: 11)
            }
            Text("多")
        }
        .font(.caption2)
        .foregroundStyle(Color.textSecondary)
        .padding(.horizontal, 20)
        .padding(.top, 6)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("热力图例：颜色越深完成越多，4 档分别是 1 到 2 件、3 到 4 件、5 到 7 件、8 件及以上")
    }
}
