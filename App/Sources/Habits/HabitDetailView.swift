import QingCore
import SwiftData
import SwiftUI

/// A habit's month calendar and streak stats. Past days can be checked or unchecked
/// to make up a missed check-in; future days cannot.
struct HabitDetailView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    let habit: Habit

    /// 1 = Sunday, 2 = Monday. Shared with the Calendar tab and Settings.
    @AppStorage("firstWeekday") private var firstWeekday = 2

    @State private var month = Calendar.current.startOfDay(for: .now)
    @State private var isEditing = false
    @State private var isConfirmingDelete = false

    private var calendar: Calendar { .current }

    var body: some View {
        let days = habit.checkedDays

        List {
            Section {
                HStack {
                    Stat(title: "本月完成", value: "\(HabitStreak.count(days, inMonthOf: month, calendar: calendar)) 天")
                    Divider()
                    Stat(title: "当前连续", value: "\(HabitStreak.current(days, today: .now, calendar: calendar)) 天")
                    Divider()
                    Stat(title: "最长连续", value: "\(HabitStreak.longest(days, calendar: calendar)) 天")
                }
                .accessibilityIdentifier("habitStats")
            }

            Section {
                monthHeader
                monthGrid(days)
            } footer: {
                Text("轻点过去的日期可以补打卡或取消打卡。")
            }
        }
        .navigationTitle(habit.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button("编辑", systemImage: "pencil") { isEditing = true }
                    Button(
                        habit.archivedAt == nil ? "归档" : "取消归档",
                        systemImage: habit.archivedAt == nil ? "archivebox" : "tray.and.arrow.up"
                    ) {
                        HabitStore.setArchived(habit, habit.archivedAt == nil)
                    }
                    Button("删除", systemImage: "trash", role: .destructive) { isConfirmingDelete = true }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
                .accessibilityLabel("更多操作")
            }
        }
        .sheet(isPresented: $isEditing) {
            HabitEditorSheet(target: .edit(habit)) { name, icon in
                HabitStore.updateHabit(habit, name: name, icon: icon)
            }
        }
        .confirmationDialog("删除习惯“\(habit.name)”？", isPresented: $isConfirmingDelete, titleVisibility: .visible) {
            Button("删除", role: .destructive) {
                HabitStore.trash(habit)
                dismiss()
            }
        } message: {
            Text("习惯和打卡记录会移到垃圾桶，30 天内可以恢复。")
        }
    }

    /// The month title. Swipe the grid to change month; VoiceOver adjusts the title or uses
    /// its "上个月" / "下个月" actions (calendar EXPERIENCE.md, Accessibility Floor).
    private var monthHeader: some View {
        let canGoForward = !calendar.isDate(month, equalTo: .now, toGranularity: .month)
        return Text(CalendarFormat.monthTitle(month, now: .now))
            .font(.headline)
            .frame(maxWidth: .infinity)
            .accessibilityAddTraits(.isHeader)
            .accessibilityValue("\(calendar.component(.year, from: month))年\(calendar.component(.month, from: month))月")
            .accessibilityAdjustableAction { direction in
                switch direction {
                case .increment: if canGoForward { shiftMonth(1) }
                case .decrement: shiftMonth(-1)
                @unknown default: break
                }
            }
            .accessibilityAction(named: "上个月") { shiftMonth(-1) }
            .accessibilityAction(named: "下个月") { if canGoForward { shiftMonth(1) } }
            .accessibilityScrollAction { edge in
                if edge == .leading, canGoForward { shiftMonth(1) } else if edge == .trailing { shiftMonth(-1) }
            }
            .accessibilityIdentifier("habitMonthTitle")
    }

    private func monthGrid(_ days: Set<String>) -> some View {
        let cells = CalendarMonth.grid(containing: month, firstWeekday: firstWeekday, calendar: calendar)
        let columns = Array(repeating: GridItem(.flexible(), spacing: 0), count: 7)

        return VStack(spacing: 6) {
            LazyVGrid(columns: columns, spacing: 0) {
                ForEach(Array(CalendarMonth.weekdaySymbols(firstWeekday: firstWeekday, calendar: CalendarFormat.symbolCalendar).enumerated()), id: \.offset) { _, symbol in
                    Text(symbol)
                        .font(.caption)
                        .foregroundStyle(Color.textSecondary)
                        .frame(maxWidth: .infinity)
                        .accessibilityHidden(true)
                }
            }
            LazyVGrid(columns: columns, spacing: 6) {
                ForEach(Array(cells.enumerated()), id: \.offset) { _, day in
                    if let day {
                        CheckInCell(
                            day: day,
                            isChecked: days.contains(HabitDay.key(for: day, calendar: calendar)),
                            isToday: calendar.isDateInToday(day),
                            isEnabled: HabitRules.canToggle(day, today: .now, calendar: calendar)
                        ) {
                            withAnimation { HabitStore.toggle(habit, on: day, in: context) }
                        }
                    } else {
                        Color.clear.frame(height: 44)
                    }
                }
            }
        }
        .padding(.vertical, 4)
        // Sideways swipe changes month. Drags starting at the screen's left edge belong to
        // the back gesture.
        .simultaneousGesture(
            DragGesture(minimumDistance: 20, coordinateSpace: .global).onEnded { value in
                let w = value.translation.width
                guard value.startLocation.x > 20, abs(w) > abs(value.translation.height), abs(w) > 40 else { return }
                if w < 0 {
                    if !calendar.isDate(month, equalTo: .now, toGranularity: .month) { shiftMonth(1) }
                } else {
                    shiftMonth(-1)
                }
            }
        )
    }

    private func shiftMonth(_ delta: Int) {
        guard let next = CalendarMonth.month(byAdding: delta, to: month, calendar: calendar) else { return }
        withAnimation(.easeOut(duration: 0.2)) { month = next }
    }
}

private struct Stat: View {
    let title: String
    let value: String

    var body: some View {
        VStack(spacing: 4) {
            Text(value).font(.headline)
            Text(title).font(.caption).foregroundStyle(Color.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

/// A day in the habit calendar: the calendar tab's cell, filled with the top heat level
/// when checked (calendar DESIGN.md, habit-cell).
private struct CheckInCell: View {
    let day: Date
    let isChecked: Bool
    let isToday: Bool
    let isEnabled: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HeatCell(day: day, count: 0, isToday: isToday, fixedLevel: isChecked ? .top : HeatLevel.none, isDimmed: !isEnabled)
                .frame(maxWidth: .infinity, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .accessibilityLabel(DayAccessibility.label(day, isToday: isToday))
        .accessibilityValue(isChecked ? "已打卡" : "未打卡")
        .accessibilityAddTraits(isChecked ? .isSelected : [])
    }
}
