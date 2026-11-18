import QingCore
import SwiftData
import SwiftUI

/// Goal detail: a large progress block, then the check-in log (counter goals) or the
/// checklist items (checklist goals).
struct GoalDetailView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    let goal: TaskItem
    /// Deletes the goal on the presenting page, which shows the undo toast after the pop.
    let onDelete: (TaskItem) -> Void

    @State private var feedback = CompletionFeedback()
    @State private var isCheckInPresented = false
    @State private var isEditingTarget = false
    @State private var targetInput = ""
    @State private var isRenaming = false
    @State private var nameInput = ""
    @FocusState private var itemFocus: UUID?

    var body: some View {
        let progress = goal.goalProgress
        List {
            Section {
                GoalHero(goal: goal, progress: progress)
            }
            if goal.goalType == .checklist {
                if GoalRules.suggestsCompletion(goal, type: .checklist, progress: SubtaskRules.progress(goal.subtasks ?? [])) {
                    Section {
                        CompletionBanner { feedback.complete(goal: goal, in: context) }
                    }
                }
                SubtaskSection(title: "检查项", task: goal, feedback: feedback, focus: $itemFocus)
            }
            if goal.goalType == .counter {
                if goal.isActiveOpen {
                    Section {
                        Button { isCheckInPresented = true } label: {
                            Text("打卡")
                                .font(.headline)
                                .foregroundStyle(Color.onBrand)
                                .frame(maxWidth: .infinity, minHeight: 44)
                                .background(Color.accentColor, in: RoundedRectangle(cornerRadius: 12))
                        }
                        .buttonStyle(.plain)
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                        .accessibilityIdentifier("detailCheckIn")
                    }
                }
                let log = CheckInRules.log(goal.checkIns ?? [])
                if !log.isEmpty {
                    Section("记录") {
                        ForEach(log, id: \.record.id) { entry in
                            CheckInLogRow(entry: entry)
                                .swipeActions(edge: .trailing) {
                                    Button("删除", systemImage: "trash", role: .destructive) {
                                        feedback.undo(entry.record, in: context)
                                    }
                                }
                        }
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .pageBackground()
        .navigationTitle(goal.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button("修改名称", systemImage: "pencil") {
                        nameInput = goal.title
                        isRenaming = true
                    }
                    if goal.goalType == .counter {
                        Button("修改总数", systemImage: "number") {
                            targetInput = "\(goal.goalTarget ?? 0)"
                            isEditingTarget = true
                        }
                    }
                    if goal.status == .completed {
                        Button("恢复为进行中", systemImage: "arrow.uturn.backward") {
                            feedback.reopen(goal, in: context)
                        }
                    } else {
                        Button("完成目标", systemImage: "checkmark.circle") {
                            feedback.complete(goal: goal, in: context)
                        }
                    }
                    Button("删除目标", systemImage: "trash", role: .destructive) {
                        dismiss()
                        onDelete(goal)
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
                .accessibilityLabel("更多操作")
                .accessibilityIdentifier("goalMenu")
            }
        }
        .alert("修改名称", isPresented: $isRenaming) {
            TextField("目标名称", text: $nameInput)
                .accessibilityIdentifier("editNameField")
            Button("取消", role: .cancel) {}
            Button("保存") { TaskStore.renameGoal(goal, to: nameInput) }
                .accessibilityIdentifier("saveName")
        }
        .alert("修改总数", isPresented: $isEditingTarget) {
            TextField("正整数", text: $targetInput)
                .keyboardType(.numberPad)
                .accessibilityIdentifier("editTargetField")
            Button("取消", role: .cancel) {}
            Button("保存") {
                if let target = GoalRules.target(from: targetInput) { goal.goalTarget = target }
            }
            .accessibilityIdentifier("saveTarget")
        }
        .sheet(isPresented: $isCheckInPresented) {
            CheckInSheet(goal: goal) { feedback.checkIn(goal, amount: $0, in: context) }
        }
        .modifier(UndoToastOverlay(feedback: feedback))
    }
}

/// Shown when every checklist item is checked; the goal still waits for the user.
struct CompletionBanner: View {
    let onComplete: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Text("全部完成，标记目标为已完成？")
                .font(.subheadline)
            Spacer(minLength: 8)
            Button("完成目标", action: onComplete)
                .font(.subheadline.weight(.semibold))
                .buttonStyle(.borderedProminent)
                .accessibilityIdentifier("completeGoalBanner")
        }
        .listRowBackground(Color.brandTint)
    }
}

/// Big numbers, a thick bar, the percentage and the goal type.
struct GoalHero: View {
    let goal: TaskItem
    let progress: GoalProgress

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("\(progress.done)")
                    .font(.largeTitle.bold().monospacedDigit())
                Text("/ \(progress.total)")
                    .font(.title3.monospacedDigit())
                    .foregroundStyle(Color.textSecondary)
            }
            GoalProgressBar(fraction: progress.fraction, height: 10)
            HStack {
                Text("\(Int((progress.fraction * 100).rounded()))%")
                Spacer()
                Text(goal.goalType == .checklist ? "清单型" : "计数型")
            }
            .font(.caption)
            .foregroundStyle(Color.textSecondary)
        }
        .padding(.vertical, 6)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("进度")
        .accessibilityValue(progress.accessibilityText)
        .accessibilityIdentifier("goalHero")
    }
}

struct CheckInLogRow: View {
    let entry: CheckInLogEntry<GoalCheckIn>

    var body: some View {
        HStack(spacing: 12) {
            Text("+\(entry.amount)")
                .font(.body.weight(.semibold).monospacedDigit())
                .foregroundStyle(Color.accentColor)
                .frame(minWidth: 44, alignment: .leading)
            Text("\(entry.before) → \(entry.after)")
                .monospacedDigit()
            Spacer()
            Text(entry.record.createdAt, format: .dateTime.month().day().hour().minute())
                .font(.caption)
                .foregroundStyle(Color.textSecondary)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("checkInLogRow")
    }
}

/// Half-height sheet: a large amount with -/+ steps, pre-filled with the last amount.
struct CheckInSheet: View {
    @Environment(\.dismiss) private var dismiss
    let goal: TaskItem
    /// Records the check-in on the presenting page, which shows the undo toast.
    let onCheckIn: (Int) -> Void

    @State private var input = ""

    private var amount: Int? { CheckInRules.amount(from: input) }

    var body: some View {
        let done = goal.goalProgress.done
        NavigationStack {
            VStack(spacing: 18) {
                HStack(spacing: 24) {
                    stepButton("minus", label: "减少") { step(-1) }
                        .disabled((amount ?? 1) <= 1)
                    TextField("", text: $input)
                        .keyboardType(.numberPad)
                        .multilineTextAlignment(.center)
                        .font(.system(size: 44, weight: .semibold).monospacedDigit())
                        .frame(width: 120)
                        .accessibilityLabel("数量")
                        .accessibilityIdentifier("checkInAmountField")
                    stepButton("plus", label: "增加") { step(1) }
                }
                Text(amount.map { "打卡后 \(done) → \(done + $0) / \(goal.goalTarget ?? 0)" } ?? "请输入正整数")
                    .font(.footnote)
                    .foregroundStyle(Color.textSecondary)
                Button {
                    guard let amount else { return }
                    onCheckIn(amount)
                    dismiss()
                } label: {
                    Text("打卡")
                        .font(.headline)
                        .foregroundStyle(Color.onBrand)
                        .frame(maxWidth: .infinity, minHeight: 48)
                        .background(Color.accentColor.opacity(amount == nil ? 0.4 : 1), in: RoundedRectangle(cornerRadius: 12))
                }
                .buttonStyle(.plain)
                .disabled(amount == nil)
                .accessibilityIdentifier("confirmCheckIn")
                Spacer(minLength: 0)
            }
            .padding(20)
            .navigationTitle(goal.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium])
        .onAppear { input = "\(CheckInRules.defaultAmount(goal.checkIns ?? []))" }
    }

    private func step(_ delta: Int) {
        input = "\(max((amount ?? 0) + delta, 1))"
    }

    private func stepButton(_ icon: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.title2.weight(.semibold))
                .foregroundStyle(Color.accentColor)
                .frame(width: 44, height: 44)
                .background(Circle().fill(Color.brandTint))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}
