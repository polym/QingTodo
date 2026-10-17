import QingCore
import SwiftData
import SwiftUI

/// Daily habits: check in for today and see the current streak.
struct HabitsTab: View {
    @Environment(\.modelContext) private var context
    @Query(filter: #Predicate<Habit> { $0.deletedAt == nil }, sort: \Habit.sortOrder)
    private var habits: [Habit]

    @State private var editing: HabitEditorTarget?
    @State private var pendingDelete: Habit?
    @State private var showArchived = false

    private var active: [Habit] { habits.filter { $0.archivedAt == nil } }
    private var archived: [Habit] { habits.filter { $0.archivedAt != nil } }

    var body: some View {
        NavigationStack {
            Group {
                if habits.isEmpty {
                    ContentUnavailableView(
                        "还没有习惯",
                        systemImage: "circle.dashed",
                        description: Text("轻点右上角 + 添加一个每天坚持的习惯")
                    )
                } else {
                    List {
                        ForEach(active) { habit in
                            row(habit)
                        }
                        if !archived.isEmpty {
                            Section(isExpanded: $showArchived) {
                                ForEach(archived) { habit in
                                    row(habit)
                                }
                            } header: {
                                Text("已归档 \(archived.count)")
                            }
                        }
                    }
                    .listStyle(.sidebar)
                }
            }
            .navigationTitle("习惯")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { editing = .new } label: { Image(systemName: "plus") }
                        .accessibilityLabel("添加习惯")
                        .accessibilityIdentifier("addHabit")
                }
            }
            .navigationDestination(for: Habit.self) { habit in
                HabitDetailView(habit: habit)
            }
            .sheet(item: $editing) { target in
                HabitEditorSheet(target: target) { name, icon in
                    switch target {
                    case .new: try? HabitStore.addHabit(named: name, icon: icon, in: context)
                    case .edit(let habit): HabitStore.updateHabit(habit, name: name, icon: icon)
                    }
                }
            }
            .confirmationDialog(
                "删除习惯“\(pendingDelete?.name ?? "")”？",
                isPresented: Binding(get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }),
                titleVisibility: .visible
            ) {
                Button("删除", role: .destructive) {
                    if let habit = pendingDelete { withAnimation { HabitStore.trash(habit) } }
                    pendingDelete = nil
                }
            } message: {
                Text("习惯和打卡记录会移到垃圾桶，30 天内可以恢复。")
            }
        }
    }

    private func row(_ habit: Habit) -> some View {
        HabitRow(habit: habit) {
            withAnimation { HabitStore.toggle(habit, on: .now, in: context) }
        }
        .contextMenu {
            Button("编辑", systemImage: "pencil") { editing = .edit(habit) }
            Button(
                habit.archivedAt == nil ? "归档" : "取消归档",
                systemImage: habit.archivedAt == nil ? "archivebox" : "tray.and.arrow.up"
            ) {
                withAnimation { HabitStore.setArchived(habit, habit.archivedAt == nil) }
            }
            Button("删除", systemImage: "trash", role: .destructive) { pendingDelete = habit }
        }
        .swipeActions(edge: .trailing) {
            Button("删除", systemImage: "trash", role: .destructive) { pendingDelete = habit }
        }
    }
}

private struct HabitRow: View {
    let habit: Habit
    let onToggleToday: () -> Void

    var body: some View {
        let days = habit.checkedDays
        let doneToday = days.contains(HabitDay.key(for: .now))
        let streak = HabitStreak.current(days, today: .now)

        HStack(spacing: 12) {
            NavigationLink(value: habit) {
                HStack(spacing: 12) {
                    Text(habit.icon ?? "✅").font(.title2)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(habit.name)
                        Text(streak > 0 ? "连续 \(streak) 天" : "今天开始吧")
                            .font(.caption)
                            .foregroundStyle(Color.textSecondary)
                    }
                }
            }
            .accessibilityLabel(habit.name)
            .accessibilityValue(streak > 0 ? "连续 \(streak) 天" : "")
            .accessibilityIdentifier("habitRow")

            Button(action: onToggleToday) {
                Image(systemName: doneToday ? "checkmark.circle.fill" : "circle")
                    .font(.title)
                    .foregroundStyle(doneToday ? Color.accentColor : .secondary)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(doneToday ? "取消今天的打卡" : "今天打卡")
            .accessibilityIdentifier("habitCheck")
        }
        .padding(.vertical, 4)
    }
}

enum HabitEditorTarget: Identifiable {
    case new
    case edit(Habit)

    var id: String {
        switch self {
        case .new: "new"
        case .edit(let habit): habit.id.uuidString
        }
    }
}

struct HabitEditorSheet: View {
    @Environment(\.dismiss) private var dismiss
    let target: HabitEditorTarget
    let onSave: (String, String?) -> Void

    @State private var name: String
    @State private var icon: String?
    @FocusState private var nameFocused: Bool

    private static let iconChoices = ["✅", "🏃", "📖", "💧", "🧘", "🌅", "🥗", "💪", "🎹", "✍️", "😴", "🚭"]

    init(target: HabitEditorTarget, onSave: @escaping (String, String?) -> Void) {
        self.target = target
        self.onSave = onSave
        switch target {
        case .new:
            _name = State(initialValue: "")
            _icon = State(initialValue: "✅")
        case .edit(let habit):
            _name = State(initialValue: habit.name)
            _icon = State(initialValue: habit.icon)
        }
    }

    private var isNew: Bool {
        if case .new = target { true } else { false }
    }

    var body: some View {
        NavigationStack {
            Form {
                TextField("习惯名称", text: $name)
                    .focused($nameFocused)
                    .accessibilityIdentifier("habitNameField")
                Section("图标") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 6), spacing: 12) {
                        ForEach(Self.iconChoices, id: \.self) { choice in
                            Button { icon = choice } label: {
                                Text(choice)
                                    .font(.title2)
                                    .frame(width: 44, height: 44)
                                    .background(Circle().fill(icon == choice ? Color.accentColor.opacity(0.2) : Color(.secondarySystemBackground)))
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(choice)
                            .accessibilityAddTraits(icon == choice ? .isSelected : [])
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
            .navigationTitle(isNew ? "添加习惯" : "编辑习惯")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") {
                        onSave(name, icon)
                        dismiss()
                    }
                    .disabled(HabitRules.name(from: name) == nil)
                    .accessibilityIdentifier("saveHabit")
                }
            }
            .onAppear { nameFocused = isNew }
        }
        .presentationDetents([.medium])
    }
}
