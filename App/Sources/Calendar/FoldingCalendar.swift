import QingCore
import SwiftUI

/// The week strip, which is the month heat map folded down to the selected day's week.
/// Unfolded it shows the whole month and pages sideways between months.
struct FoldingCalendar: View {
    /// Room for the 36pt cell, today's dot and the scaled selection ring, which the
    /// clipped grid would otherwise cut off.
    static let rowHeight: CGFloat = 62

    let months: [Date]
    let selectedDay: Date
    @Binding var visibleMonth: Date?
    let isOpen: Bool
    let counts: [Date: Int]
    /// Open tasks per future day, for the planned dots.
    let plannedCounts: [Date: Int]
    let today: Date
    let firstWeekday: Int
    let onSelect: (Date) -> Void
    let onSetOpen: (Bool) -> Void

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast

    private var calendar: Calendar { .current }

    var body: some View {
        let shown = visibleMonth ?? selectedDay
        VStack(spacing: 0) {
            weekdayRow
            ScrollView(.horizontal) {
                LazyHStack(alignment: .top, spacing: 0) {
                    ForEach(months, id: \.self) { month in
                        monthGrid(month)
                            .containerRelativeFrame(.horizontal)
                    }
                }
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.paging)
            .scrollPosition(id: $visibleMonth)
            .scrollIndicators(.hidden)
            .scrollDisabled(!isOpen)
            .frame(height: isOpen ? CGFloat(rows(of: shown)) * Self.rowHeight : Self.rowHeight, alignment: .top)
            .clipped()
            if isOpen {
                // A footer under the grid, lined up with the first column's squares.
                Text(monthSummary(shown) ?? "这个月还没开始")
                    .font(.footnote)
                    .foregroundStyle(Color.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.leading, 9)
                    .padding(.top, 2)
                    .transition(.opacity)
                    .accessibilityIdentifier("calendarMonthSummary")
                HeatLegend()
                    .transition(.opacity)
            }
            handle
        }
        .padding(.horizontal, 8)
        .padding(.top, 8)
        .background(Color.card, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay {
            if contrast == .increased {
                RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(Color.goalInkSecondary, lineWidth: 1)
            }
        }
        .shadow(color: colorScheme == .light ? .black.opacity(0.04) : .clear, radius: 12, y: 3)
        .padding(.horizontal, 13)
        .padding(.top, 4)
        .padding(.bottom, 8)
        .contentShape(Rectangle())
        // Vertical drags fold and unfold; horizontal ones belong to the month pager.
        .simultaneousGesture(
            DragGesture(minimumDistance: 12).onEnded { value in
                let h = value.translation.height
                guard abs(h) > abs(value.translation.width) else { return }
                if h > 30 { onSetOpen(true) } else if h < -30 { onSetOpen(false) }
            }
        )
        .sensoryFeedback(.selection, trigger: selectedDay)
    }

    private var weekdayRow: some View {
        let symbols = CalendarMonth.weekdaySymbols(firstWeekday: firstWeekday, calendar: CalendarFormat.symbolCalendar)
        let selectedColumn = (calendar.component(.weekday, from: selectedDay) - firstWeekday + 7) % 7
        return HStack(spacing: 0) {
            ForEach(Array(symbols.enumerated()), id: \.offset) { index, symbol in
                Text(symbol)
                    .font(.caption2)
                    .fontWeight(index == selectedColumn ? .semibold : .regular)
                    .foregroundStyle(index == selectedColumn ? Color.goalInk : Color.textSecondary)
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    .frame(maxWidth: .infinity)
            }
        }
        .padding(.top, 2)
        .accessibilityHidden(true)
    }

    private var handle: some View {
        Button { onSetOpen(!isOpen) } label: {
            Capsule()
                .fill(Color(.tertiaryLabel))
                .frame(width: 36, height: 5)
                .frame(maxWidth: .infinity, minHeight: 16)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isOpen ? "收起月历" : "展开月历")
    }

    private func monthGrid(_ month: Date) -> some View {
        let weeks = CalendarMonth.weeks(containing: month, firstWeekday: firstWeekday, calendar: calendar)
        // Folded, the grid of the selected day's month slides up so only its week shows.
        let foldedRow = weeks.firstIndex { $0.contains(selectedDay) } ?? 0
        let height = isOpen ? CGFloat(weeks.count) * Self.rowHeight : Self.rowHeight
        return VStack(spacing: 0) {
            ForEach(Array(weeks.enumerated()), id: \.offset) { _, week in
                HStack(spacing: 0) {
                    ForEach(week, id: \.self) { day in
                        cell(day, in: month)
                    }
                }
                .frame(height: Self.rowHeight)
            }
        }
        .offset(y: isOpen ? 0 : -CGFloat(foldedRow) * Self.rowHeight)
        .frame(height: height, alignment: .top)
        .clipped()
    }

    @ViewBuilder
    private func cell(_ day: Date, in month: Date) -> some View {
        let inRange = (months.first.map { day >= $0 } ?? false) && day <= lastDay
        if !inRange {
            Color.clear.frame(maxWidth: .infinity).accessibilityHidden(true)
        } else {
            // Neighboring months' days complete the folded week and hide when unfolded.
            let isNeighbor = !calendar.isDate(day, equalTo: month, toGranularity: .month)
            let hidden = isOpen && isNeighbor
            let count = counts[day] ?? 0
            let planned = plannedCounts[day] ?? 0
            let isFuture = day > today
            let isToday = day == today
            Button { onSelect(day) } label: {
                // 8pt keeps today's dot clear of the selection ring.
                VStack(spacing: 8) {
                    HeatCell(day: day, count: count, isSelected: day == selectedDay && !hidden, isFuture: isFuture, plannedCount: planned)
                    TodayDot(visible: isToday)
                }
                .frame(maxWidth: .infinity, minHeight: Self.rowHeight)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .opacity(hidden ? 0 : 1)
            .allowsHitTesting(!hidden)
            .accessibilityHidden(hidden)
            .accessibilityLabel(DayAccessibility.label(day, isToday: isToday))
            .accessibilityValue(DayAccessibility.value(count: count, isFuture: isFuture, plannedCount: planned))
            .accessibilityAddTraits(day == selectedDay ? .isSelected : [])
            .accessibilityShowsLargeContentViewer {
                Text(DayAccessibility.largeContent(day, count: count, isFuture: isFuture, plannedCount: planned))
            }
            .accessibilityIdentifier("calendarDay")
        }
    }

    private var lastDay: Date {
        guard let last = months.last, let end = calendar.dateInterval(of: .month, for: last)?.end else { return .distantPast }
        return calendar.date(byAdding: .day, value: -1, to: end) ?? .distantPast
    }

    private func rows(of month: Date) -> Int {
        CalendarMonth.weeks(containing: month, firstWeekday: firstWeekday, calendar: calendar).count
    }

    /// Nil for months that have not started yet.
    private func monthSummary(_ month: Date) -> String? {
        guard let interval = calendar.dateInterval(of: .month, for: month), interval.start <= today else { return nil }
        let inMonth = counts.filter { interval.contains($0.key) }
        let total = inMonth.values.reduce(0, +)
        return total == 0 ? "这个月没有完成记录" : "完成 \(total) 件事 · \(inMonth.count) 天有记录"
    }
}

/// "少 ▢▢▢■ 多" under the unfolded month.
private struct HeatLegend: View {
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        HStack(spacing: 4) {
            Text("少")
            ForEach([HeatLevel.low, .medium, .high, .top], id: \.self) { level in
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(Color.heatFill(level))
                    .overlay {
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .strokeBorder(contrast == .increased ? Color.goalInkSecondary : (level == .low ? .heatLowStroke : .clear), lineWidth: 1)
                    }
                    .frame(width: 12, height: 12)
            }
            Text("多")
        }
        .font(.caption2)
        .foregroundStyle(Color.textSecondary)
        .frame(maxWidth: .infinity)
        .padding(.top, 6)
        .accessibilityHidden(true)
    }
}
