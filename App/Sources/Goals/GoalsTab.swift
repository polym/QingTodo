import QingCore
import SwiftData
import SwiftUI

/// The Goals tab: goals in progress, then a collapsible group of finished goals.
struct GoalsTab: View {
    @Environment(\.modelContext) private var context
    @Query(filter: #Predicate<TaskItem> { $0.kindRaw == "goal" && $0.deletedAt == nil })
    private var goals: [TaskItem]

    @AppStorage("goalsCompletedCollapsed") private var completedCollapsed = true
    @State private var isNewGoalPresented = false

    var body: some View {
        let active = GoalRules.active(goals)
        let completed = GoalRules.completed(goals)

        NavigationStack {
            Group {
                if active.isEmpty && completed.isEmpty {
                    ContentUnavailableView(
                        "还没有目标",
                        systemImage: "target",
                        description: Text("轻点 + 新建一个目标")
                    )
                    .accessibilityIdentifier("goalsEmpty")
                } else {
                    List {
                        if !active.isEmpty {
                            Section("进行中 · \(active.count)") {
                                ForEach(active) { GoalRow(goal: $0) }
                            }
                        }
                        if !completed.isEmpty {
                            Section {
                                if !completedCollapsed {
                                    ForEach(completed) { GoalRow(goal: $0) }
                                }
                            } header: {
                                CompletedHeader(count: completed.count, isCollapsed: completedCollapsed) {
                                    withAnimation { completedCollapsed.toggle() }
                                }
                            }
                        }
                    }
                    .listStyle(.plain)
                    .scrollContentBackground(.hidden)
                    .pageBackground()
                }
            }
            .navigationTitle("目标进度")
            .overlay(alignment: .bottomTrailing) {
                AddButton(label: "新建目标", identifier: "addGoal") { isNewGoalPresented = true }
                    .padding(20)
            }
            .sheet(isPresented: $isNewGoalPresented) {
                NewGoalSheet { name, type, target in
                    try? TaskStore.addGoal(named: name, type: type, targetInput: target, in: context)
                }
            }
        }
    }
}

extension TaskItem {
    /// Progress for a goal row. Counter goals count check-ins (added with check-ins).
    var goalProgress: GoalProgress {
        switch goalType {
        case .checklist: GoalProgress(SubtaskRules.progress(subtasks ?? []))
        case .counter, nil: GoalProgress(done: 0, total: goalTarget ?? 0)
        }
    }
}

/// Two lines: the name (with the type icon), then a thin progress bar and its numbers.
struct GoalRow: View {
    let goal: TaskItem

    var body: some View {
        let progress = goal.goalProgress
        let finished = goal.status == .completed
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(goal.title)
                    .font(.body.weight(.medium))
                    .foregroundStyle(finished ? Color.textSecondary : .primary)
                Spacer(minLength: 8)
                if goal.goalType == .checklist {
                    Image(systemName: "checklist")
                        .foregroundStyle(Color.textSecondary)
                }
            }
            HStack(spacing: 10) {
                GoalProgressBar(fraction: progress.fraction)
                Text(progress.text)
                    .font(.footnote.monospacedDigit())
                    .foregroundStyle(Color.textSecondary)
            }
        }
        .padding(.vertical, 6)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(goal.title)
        .accessibilityValue(progress.accessibilityText)
        .accessibilityIdentifier("goalRow")
    }
}

struct GoalProgressBar: View {
    let fraction: Double
    var height: CGFloat = 6

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.brandTint)
                Capsule().fill(Color.accentColor)
                    .frame(width: proxy.size.width * fraction)
            }
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }
}

/// Name, type (locked after creation), and the target for counter goals.
struct NewGoalSheet: View {
    @Environment(\.dismiss) private var dismiss
    let onCreate: (String, GoalType, String) -> Void

    @State private var name = ""
    @State private var type: GoalType = .counter
    @State private var target = ""
    @FocusState private var nameFocused: Bool

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("目标名称", text: $name)
                        .focused($nameFocused)
                        .accessibilityIdentifier("goalNameField")
                }
                Section {
                    Picker("类型", selection: $type) {
                        Text("计数").tag(GoalType.counter)
                        Text("清单").tag(GoalType.checklist)
                    }
                    .pickerStyle(.segmented)
                    .accessibilityIdentifier("goalTypePicker")
                } header: {
                    Text("类型")
                } footer: {
                    Text("创建后不能修改类型")
                }
                if type == .counter {
                    Section {
                        TextField("正整数", text: $target)
                            .keyboardType(.numberPad)
                            .accessibilityIdentifier("goalTargetField")
                    } header: {
                        Text("总数")
                    } footer: {
                        Text("每次打卡可以输入数量，超过总数后还能继续打卡")
                    }
                }
            }
            .navigationTitle("新建目标")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("创建") {
                        onCreate(name, type, target)
                        dismiss()
                    }
                    .disabled(!GoalRules.canCreate(name: name, type: type, targetInput: target))
                    .accessibilityIdentifier("createGoal")
                }
            }
            .onAppear { nameFocused = true }
        }
        .presentationDetents([.large])
    }
}
