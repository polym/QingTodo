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

    private var monthHeader: some View {
        HStack {
            Button { shiftMonth(-1) } label: { Image(systemName: "chevron.left") }
                .accessibilityLabel("上个月")
            Spacer()
            Text(month, format: .dateTime.year().month(.wide))
                .font(.headline)
            Spacer()
            Button { shiftMonth(1) } label: { Image(systemName: "chevron.right") }
                .accessibilityLabel("下个月")
                .disabled(calendar.isDate(month, equalTo: .now, toGranularity: .month))
        }
        .buttonStyle(.borderless)
    }

    private func monthGrid(_ days: Set<String>) -> some View {
        let cells = CalendarMonth.grid(containing: month, firstWeekday: firstWeekday, calendar: calendar)
        let columns = Array(repeating: GridItem(.flexible(), spacing: 0), count: 7)

        return VStack(spacing: 6) {
            LazyVGrid(columns: columns, spacing: 0) {
                ForEach(Array(CalendarMonth.weekdaySymbols(firstWeekday: firstWeekday, calendar: calendar).enumerated()), id: \.offset) { _, symbol in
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
                        Color.clear.frame(height: 40)
                    }
                }
            }
        }
        .padding(.vertical, 4)
    }

    private func shiftMonth(_ delta: Int) {
        guard let next = CalendarMonth.month(byAdding: delta, to: month, calendar: calendar) else { return }
        month = next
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

private struct CheckInCell: View {
    let day: Date
    let isChecked: Bool
    let isToday: Bool
    let isEnabled: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            Text(day, format: .dateTime.day())
                .font(.subheadline.monospacedDigit())
                .fontWeight(isToday ? .bold : .regular)
                .foregroundStyle(isChecked ? Color.white : (isEnabled ? Color.primary : Color.secondary.opacity(0.5)))
                .frame(width: 36, height: 36)
                .background(Circle().fill(isChecked ? Color.accentColor : .clear))
                .overlay(Circle().stroke(isToday && !isChecked ? Color.accentColor : .clear, lineWidth: 1.5))
                .frame(maxWidth: .infinity, minHeight: 40)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .accessibilityLabel(Text(day, format: .dateTime.month().day()))
        .accessibilityValue(isChecked ? "已打卡" : "未打卡")
        .accessibilityAddTraits(isChecked ? .isSelected : [])
    }
}
