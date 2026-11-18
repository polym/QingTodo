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
    @State private var feedback = CompletionFeedback()
    @State private var detailGoal: TaskItem?
    @State private var checkInGoal: TaskItem?
    /// A just-created checklist goal, opened once the new goal sheet has closed.
    @State private var createdChecklist: TaskItem?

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
                                ForEach(active) { row($0) }
                            }
                        }
                        if !completed.isEmpty {
                            Section {
                                if !completedCollapsed {
                                    ForEach(completed) { row($0) }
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
            .sheet(isPresented: $isNewGoalPresented, onDismiss: openCreatedChecklist) {
                NewGoalSheet { name, type, target in
                    let goal = try? TaskStore.addGoal(named: name, type: type, targetInput: target, in: context)
                    if type == .checklist { createdChecklist = goal }
                }
            }
            .sheet(item: $checkInGoal) { goal in
                CheckInSheet(goal: goal) { feedback.checkIn(goal, amount: $0, in: context) }
            }
            .navigationDestination(item: $detailGoal) { goal in
                GoalDetailView(goal: goal) { feedback.delete(goal: $0, in: context) }
            }
            .modifier(UndoToastOverlay(feedback: feedback))
            .modifier(CelebrationOverlay(feedback: feedback))
        }
    }

    private func openCreatedChecklist() {
        guard let goal = createdChecklist else { return }
        createdChecklist = nil
        detailGoal = goal
    }

    private func row(_ goal: TaskItem) -> some View {
        let reached = goal.goalType == .counter && GoalRules.suggestsCompletion(goal, progress: goal.goalProgress)
        return GoalRow(
            goal: goal,
            onOpen: { detailGoal = goal },
            onQuickCheckIn: { feedback.checkIn(goal, amount: $0, in: context) },
            onCheckIn: { checkInGoal = goal },
            onComplete: reached ? { feedback.complete(goal: goal, in: context) } : nil
        )
        .listRowBackground(reached
            ? LinearGradient(colors: [Color.badgeGoalFill, .clear], startPoint: .leading, endPoint: .trailing)
            : LinearGradient(colors: [.clear], startPoint: .leading, endPoint: .trailing))
    }
}

extension TaskItem {
    /// Progress for a goal row: check-in total for counters, checked items for checklists.
    var goalProgress: GoalProgress {
        switch goalType {
        case .checklist: GoalProgress(SubtaskRules.progress(subtasks ?? []))
        case .counter, nil: CheckInRules.progress(checkIns ?? [], target: goalTarget ?? 0)
        }
    }
}

/// Two lines: the name with its action (quick check-in for counters, type icon for
/// checklists), then a thin progress bar and its numbers. Tapping the row opens the goal.
struct GoalRow: View {
    let goal: TaskItem
    let onOpen: () -> Void
    /// Checks in the last amount right away.
    let onQuickCheckIn: (Int) -> Void
    /// Opens the amount sheet.
    let onCheckIn: () -> Void
    /// Set when a counter goal reached its total: finishes it from the row.
    var onComplete: (() -> Void)?

    var body: some View {
        let progress = goal.goalProgress
        let finished = goal.status == .completed
        VStack(alignment: .leading, spacing: 10) {
        HStack(alignment: .top, spacing: 12) {
            Button(action: onOpen) {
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
                        if progress.isReached && goal.goalType == .counter {
                            Text(progress.statusText)
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(Color.brand)
                        }
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(goal.title)
            .accessibilityValue(progress.accessibilityText)
            .accessibilityHint("打开目标详情")
            .accessibilityAddTraits(.isButton)
            .accessibilityIdentifier("goalRow")

            if goal.goalType == .counter && goal.isActiveOpen {
                QuickCheckInButton(
                    amount: CheckInRules.defaultAmount(goal.checkIns ?? []),
                    onCheckIn: onQuickCheckIn,
                    onLongPress: onCheckIn
                )
                .padding(.vertical, -6)
            }
        }
            if let onComplete {
                HStack {
                    Text("达到总数了")
                        .font(.subheadline)
                    Spacer(minLength: 8)
                    Button("完成目标", action: onComplete)
                        .font(.subheadline.weight(.semibold))
                        .buttonStyle(.borderedProminent)
                        .accessibilityIdentifier("reachedComplete")
                }
            }
        }
        .padding(.vertical, 6)
    }
}

/// "+N": a tap checks in N (the last amount), a long press opens the amount sheet.
/// VoiceOver gets the sheet as a custom action, since it cannot long press.
struct QuickCheckInButton: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let amount: Int
    let onCheckIn: (Int) -> Void
    let onLongPress: () -> Void

    @State private var taps = 0

    var body: some View {
        Text("+\(amount)")
            .font(.subheadline.weight(.bold).monospacedDigit())
            .foregroundStyle(Color.onBrand)
            .padding(.horizontal, 12)
            .frame(minWidth: 52, minHeight: 34)
            .background(Color.accentColor, in: Capsule())
            .shadow(color: Color.accentColor.opacity(0.35), radius: 5, y: 3)
            .phaseAnimator([false, true], trigger: taps) { content, pressed in
                content.scaleEffect(pressed && !reduceMotion ? 0.88 : 1)
            } animation: { _ in .spring(response: 0.18, dampingFraction: 0.6) }
            .overlay(alignment: .top) { floatingAmount }
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(Rectangle())
            .onTapGesture {
                taps += 1
                onCheckIn(amount)
            }
            .onLongPressGesture(minimumDuration: 0.4, perform: onLongPress)
            .accessibilityElement(children: .ignore)
            .accessibilityAddTraits(.isButton)
            .accessibilityLabel("打卡 \(amount)")
            .accessibilityAction { onCheckIn(amount) }
            .accessibilityAction(named: "输入数量", onLongPress)
            .accessibilityIdentifier("quickCheckIn")
    }

    /// "+N" rising out of the button after each tap; skipped under Reduce Motion.
    @ViewBuilder private var floatingAmount: some View {
        if taps > 0 && !reduceMotion {
            Text("+\(amount)")
                .font(.subheadline.weight(.bold).monospacedDigit())
                .foregroundStyle(Color.accentColor)
                .keyframeAnimator(initialValue: 1.0, trigger: taps) { content, progress in
                    content.offset(y: -34 * progress).opacity(1 - progress)
                } keyframes: { _ in
                    MoveKeyframe(0)
                    LinearKeyframe(1, duration: 0.9)
                }
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }
}

struct GoalProgressBar: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let fraction: Double
    var height: CGFloat = 6

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.brandTint)
                Capsule().fill(Color.accentColor)
                    .frame(width: proxy.size.width * fraction)
            }
            .animation(reduceMotion ? nil : .easeOut(duration: 0.5), value: fraction)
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
