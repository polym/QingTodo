import QingCore
import SwiftUI

/// One week of heat cells above the day page. Tap a day to select it; swipe the strip
/// sideways to move a week.
struct WeekStrip: View {
    let selectedDay: Date
    let counts: [Date: Int]
    /// Open tasks per future day, for the planned dots.
    let plannedCounts: [Date: Int]
    let today: Date
    let firstWeekday: Int
    /// Selects a day; the day page slides in from the side it lies on.
    let onSelect: (Date) -> Void

    private var calendar: Calendar { .current }

    var body: some View {
        let week = CalendarMonth.week(containing: selectedDay, firstWeekday: firstWeekday, calendar: calendar)
        let symbols = CalendarMonth.weekdaySymbols(firstWeekday: firstWeekday, calendar: calendar)
        HStack(spacing: 0) {
            ForEach(Array(week.enumerated()), id: \.offset) { index, day in
                column(day: day, symbol: symbols[index])
            }
        }
        .padding(.horizontal, 8)
        .padding(.top, 2)
        .padding(.bottom, 6)
        .frame(minHeight: 64)
        .background(Color.stripBackground)
        .overlay(alignment: .bottom) { Divider() }
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 20).onEnded { value in
                guard abs(value.translation.width) > abs(value.translation.height),
                      abs(value.translation.width) > 40 else { return }
                shiftWeek(value.translation.width < 0 ? 1 : -1)
            }
        )
        .accessibilityElement(children: .contain)
        .accessibilityLabel("周")
        .accessibilityScrollAction { edge in
            switch edge {
            case .leading: shiftWeek(-1)
            case .trailing: shiftWeek(1)
            default: break
            }
        }
    }

    private func column(day: Date, symbol: String) -> some View {
        let isSelected = calendar.isDate(day, inSameDayAs: selectedDay)
        let isToday = calendar.isDate(day, inSameDayAs: today)
        let isFuture = day > today
        let count = counts[day] ?? 0
        let planned = plannedCounts[day] ?? 0
        return VStack(spacing: 4) {
            Text(symbol)
                .font(.caption2)
                .fontWeight(isSelected ? .semibold : .regular)
                .foregroundStyle(isSelected ? Color.brand : Color.textSecondary)
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                .accessibilityHidden(true)
            Button { onSelect(day) } label: {
                HeatCell(day: day, count: count, isSelected: isSelected, isFuture: isFuture, plannedCount: planned)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .sensoryFeedback(.selection, trigger: isSelected) { _, selected in selected }
            .accessibilityLabel(DayAccessibility.label(day, isToday: isToday))
            .accessibilityValue(DayAccessibility.value(count: count, isFuture: isFuture, plannedCount: planned))
            .accessibilityAddTraits(isSelected ? .isSelected : [])
            .accessibilityAction(named: "上一周") { shiftWeek(-1) }
            .accessibilityAction(named: "下一周") { shiftWeek(1) }
            .accessibilityShowsLargeContentViewer {
                Text(DayAccessibility.largeContent(day, count: count, isFuture: isFuture, plannedCount: planned))
            }
            .accessibilityIdentifier("weekDay")
            TodayDot(visible: isToday)
        }
        .frame(maxWidth: .infinity)
    }

    private func shiftWeek(_ delta: Int) {
        guard let target = calendar.date(byAdding: .day, value: 7 * delta, to: selectedDay) else { return }
        onSelect(target)
        let week = CalendarMonth.week(containing: target, firstWeekday: firstWeekday, calendar: calendar)
        if let first = week.first, let last = week.last {
            let range = "\(first.formatted(.dateTime.month().day()))到\(last.formatted(.dateTime.month().day()))"
            AccessibilityNotification.Announcement(range).post()
        }
    }
}
