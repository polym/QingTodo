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
                if GoalRules.suggestsCompletion(goal, progress: progress) {
                    Section {
                        CompletionBanner { feedback.complete(goal: goal, in: context) }
                    }
                }
                SubtaskSection(title: "检查项", task: goal, feedback: feedback, focus: $itemFocus)
            }
            if goal.goalType == .counter {
                if GoalRules.suggestsCompletion(goal, progress: progress) {
                    Section {
                        CompletionBanner(message: "达到总数了", identifier: "reachedComplete") {
                            feedback.complete(goal: goal, in: context)
                        }
                    }
                }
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
        .modifier(CelebrationOverlay(feedback: feedback))
    }
}

/// Shown when every checklist item is checked; the goal still waits for the user.
struct CompletionBanner: View {
    var message = "全部完成，标记目标为已完成？"
    var identifier = "completeGoalBanner"
    let onComplete: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Text(message)
                .font(.subheadline)
            Spacer(minLength: 8)
            Button("完成目标", action: onComplete)
                .font(.subheadline.weight(.semibold))
                .buttonStyle(.borderedProminent)
                .accessibilityIdentifier(identifier)
        }
        .listRowBackground(Color.brandTint)
    }
}

/// The card shown when a check-in reaches the goal's total: finish the goal or keep going.
/// Modal for VoiceOver; tapping outside or escape keeps going. Confetti falls for two
/// seconds unless Reduce Motion is on, which also swaps the spring for a fade.
struct CelebrationOverlay: ViewModifier {
    @Environment(\.modelContext) private var context
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let feedback: CompletionFeedback

    func body(content: Content) -> some View {
        content.overlay {
            if let goal = feedback.celebratingGoal {
                ZStack {
                    Color.scrim.opacity(0.3)
                        .ignoresSafeArea()
                        .onTapGesture { feedback.endCelebration(completing: false, in: context) }
                        .accessibilityHidden(true)
                    if !reduceMotion { Confetti().ignoresSafeArea().allowsHitTesting(false) }
                    CelebrationCard(goal: goal) { completing in
                        feedback.endCelebration(completing: completing, in: context)
                    }
                    .padding(.horizontal, 24)
                    .transition(reduceMotion ? .opacity : .scale(scale: 0.85).combined(with: .opacity))
                }
                .transition(.opacity)
            }
        }
        .animation(reduceMotion ? .easeOut(duration: 0.2) : .spring(response: 0.3, dampingFraction: 0.8), value: feedback.celebratingGoal?.id)
    }
}

private struct CelebrationCard: View {
    let goal: TaskItem
    let onClose: (_ completing: Bool) -> Void
    @AccessibilityFocusState private var titleFocused: Bool

    var body: some View {
        let progress = goal.goalProgress
        VStack(spacing: 6) {
            Image(systemName: "medal.fill")
                .font(.system(size: 44))
                .foregroundStyle(Color.brand)
                .accessibilityHidden(true)
            Text("\(goal.title) 达成了")
                .font(.title3.bold())
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)
                .accessibilityFocused($titleFocused)
            Text(CheckInRules.celebrationSubtitle(progress: progress, days: CheckInRules.daysTaken(from: goal.createdAt, to: .now)))
                .font(.subheadline)
                .foregroundStyle(Color.textSecondary)
                .padding(.bottom, 10)
            HStack(spacing: 8) {
                button("继续打卡", fill: Color.surfaceChip, text: .primary, id: "celebrationContinue") { onClose(false) }
                button("完成目标", fill: Color.brand, text: Color.onBrand, id: "celebrationComplete") { onClose(true) }
            }
        }
        .padding(22)
        .frame(maxWidth: 360)
        .background(Color.card, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
        .shadow(color: .black.opacity(0.25), radius: 30, y: 24)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape) { onClose(false) }
        .accessibilityIdentifier("celebration")
        .onAppear { titleFocused = true }
    }

    private func button(_ title: String, fill: Color, text: Color, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.body.weight(.semibold))
                .foregroundStyle(text)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(fill, in: RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
    }
}

/// Brand-colored pieces falling for two seconds, then removed so the app goes idle again.
private struct Confetti: View {
    @State private var start = Date.now
    @State private var isDone = false
    private static let colors: [Color] = [.brand, .brandCheck, .priority(.medium), .priority(.low), .priority(.high), .brandTint]

    var body: some View {
        if !isDone { falling.task { try? await Task.sleep(for: .seconds(2.4)); isDone = true } }
    }

    private var falling: some View {
        TimelineView(.animation) { timeline in
            Canvas { context, size in
                let t = timeline.date.timeIntervalSince(start)
                guard t < 2.4 else { return }
                for i in 0..<28 {
                    // Fixed pseudo-random spread per piece, so the fall is the same every frame.
                    let x = size.width * Double((i * 37) % 100) / 100
                    let delay = Double((i * 53) % 10) / 10 * 0.6
                    let fall = max(t - delay, 0)
                    let y = -12 + fall * size.height / 1.6
                    let rect = CGRect(x: x, y: y, width: 7, height: 11)
                    context.drawLayer { layer in
                        layer.translateBy(x: rect.midX, y: rect.midY)
                        layer.rotate(by: .degrees(fall * 360 + Double(i * 40)))
                        layer.fill(Path(roundedRect: CGRect(x: -3.5, y: -5.5, width: 7, height: 11), cornerRadius: 2),
                                   with: .color(Self.colors[i % Self.colors.count]))
                    }
                }
            }
        }
        .accessibilityHidden(true)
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

/// Half-height sheet: a large amount with -/+ steps and quick amounts, pre-filled with the
/// last amount. The keyboard only comes up when the number is tapped; the sheet then grows
/// to full height so the check-in button stays above it.
struct CheckInSheet: View {
    @Environment(\.dismiss) private var dismiss
    let goal: TaskItem
    /// Records the check-in on the presenting page, which shows the undo toast.
    let onCheckIn: (Int) -> Void

    @State private var input = ""
    @State private var detent: PresentationDetent = .medium
    @FocusState private var amountFocused: Bool
    /// Return can reach both the field's submit and the default button; check in once.
    @State private var didConfirm = false

    private var amount: Int? { CheckInRules.amount(from: input) }

    var body: some View {
        let done = goal.goalProgress.done
        NavigationStack {
            VStack(spacing: 16) {
                HStack(spacing: 24) {
                    stepButton("minus", label: "减少") { step(-1) }
                        .disabled((amount ?? 1) <= 1)
                    TextField("", text: $input)
                        .keyboardType(.numberPad)
                        .focused($amountFocused)
                        .multilineTextAlignment(.center)
                        .font(.system(size: 44, weight: .semibold).monospacedDigit())
                        .frame(width: 120)
                        .onSubmit(confirm)
                        .accessibilityLabel("数量")
                        .accessibilityIdentifier("checkInAmountField")
                    stepButton("plus", label: "增加") { step(1) }
                }
                HStack(spacing: 8) {
                    ForEach(CheckInRules.quickAmounts, id: \.self) { value in
                        Chip(title: "\(value)", isSelected: amount == value) { input = "\(value)" }
                            .accessibilityIdentifier("amountChip.\(value)")
                    }
                }
                Text(amount.map { CheckInRules.preview(done: done, amount: $0, target: goal.goalTarget ?? 0) } ?? "请输入正整数")
                    .font(.footnote)
                    .foregroundStyle(Color.textSecondary)
                Button(action: confirm) {
                    Text(amount.map { CheckInRules.buttonTitle(amount: $0) } ?? "打卡")
                        .font(.headline)
                        .foregroundStyle(Color.onBrand)
                        .frame(maxWidth: .infinity, minHeight: 48)
                        .background(Color.accentColor.opacity(amount == nil ? 0.4 : 1), in: RoundedRectangle(cornerRadius: 12))
                }
                .buttonStyle(.plain)
                .disabled(amount == nil)
                .keyboardShortcut(.defaultAction)
                .accessibilityIdentifier("confirmCheckIn")
                Spacer(minLength: 0)
            }
            .padding(20)
            .navigationTitle(goal.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                        .keyboardShortcut(.cancelAction)
                }
            }
        }
        .presentationDetents([.medium, .large], selection: $detent)
        .onChange(of: amountFocused) { _, focused in
            if focused { withAnimation { detent = .large } }
        }
        .onAppear { input = "\(CheckInRules.defaultAmount(goal.checkIns ?? []))" }
    }

    private func confirm() {
        guard let amount, !didConfirm else { return }
        didConfirm = true
        onCheckIn(amount)
        dismiss()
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
