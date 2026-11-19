import QingCore
import SwiftData
import SwiftUI

/// The two pages of the Goals tab, switched in the navigation bar like the Tasks tab.
enum GoalsSegment: Hashable {
    case active, completed
}

/// The Goals tab (goal-progress EXPERIENCE.md, bento): an inline bar with 进行中 / 已完成,
/// the week block, the goals, and a "新目标" capsule above the tab bar.
struct GoalsTab: View {
    @Environment(\.modelContext) private var context
    @Query(filter: #Predicate<TaskItem> { $0.kindRaw == "goal" && $0.deletedAt == nil })
    private var goals: [TaskItem]

    @AppStorage("firstWeekday") private var firstWeekday = 2
    /// Cold start shows goals in progress.
    @State private var segment: GoalsSegment = .active
    @State private var isNewGoalPresented = false
    @State private var isSettingsPresented = false
    @State private var feedback = CompletionFeedback()
    @State private var detailGoal: TaskItem?
    @State private var checkInGoal: TaskItem?
    /// A just-created checklist goal, opened once the new goal sheet has closed.
    @State private var createdChecklist: TaskItem?

    var body: some View {
        let active = GoalRules.active(goals)
        let completed = GoalRules.completed(goals)
        let shown = segment == .active ? active : completed

        NavigationStack {
            List {
                WeekBlock(card: overview(active: active), reached: reachedCount(active))
                if segment == .completed && completed.isEmpty {
                    Text("完成的目标会出现在这里")
                        .font(.subheadline)
                        .foregroundStyle(Color.goalInkSecondary)
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                }
                ForEach(shown) { row($0) }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(Color.goalPage.ignoresSafeArea())
            // Not displayed (the segmented switch takes its place) but names the bar.
            .navigationTitle("目标进度")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) { segmentedSwitch(active: active.count, completed: completed.count) }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button("设置", systemImage: "gearshape") { isSettingsPresented = true }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                    .accessibilityLabel("更多")
                    .accessibilityIdentifier("goalsMore")
                }
            }
            .safeAreaInset(edge: .bottom) {
                VStack(spacing: 0) {
                    ToastSlot(feedback: feedback)
                    NewGoalCapsule { isNewGoalPresented = true }
                        .padding(.bottom, 10)
                }
            }
            .sheet(isPresented: $isNewGoalPresented, onDismiss: openCreatedChecklist) {
                NewGoalSheet { name, type, target, unit in
                    let goal = try? TaskStore.addGoal(named: name, type: type, targetInput: target, unitInput: unit, in: context)
                    if type == .checklist { createdChecklist = goal }
                }
            }
            .sheet(isPresented: $isSettingsPresented) { SettingsView() }
            .sheet(item: $checkInGoal) { goal in
                CheckInSheet(goal: goal) { feedback.checkIn(goal, amount: $0, in: context) }
            }
            .navigationDestination(item: $detailGoal) { goal in
                GoalDetailView(goal: goal) { feedback.delete(goal: $0, in: context) }
            }
            .modifier(CelebrationOverlay(feedback: feedback))
        }
    }

    private func segmentedSwitch(active: Int, completed: Int) -> some View {
        Picker("目标页面", selection: $segment) {
            segmentLabel("进行中", count: active).tag(GoalsSegment.active)
            segmentLabel("已完成", count: completed).tag(GoalsSegment.completed)
        }
        .pickerStyle(.segmented)
        .fixedSize()
        .accessibilityIdentifier("goalsSegment")
    }

    private func segmentLabel(_ title: String, count: Int) -> some View {
        Text(count > 0 ? "\(title) \(count)" : title)
            .accessibilityLabel(count > 0 ? "\(title)，\(count) 个" : title)
    }

    private func reachedCount(_ active: [TaskItem]) -> Int {
        active.filter { $0.goalType == .counter && $0.goalProgress.isReached }.count
    }

    private func overview(active: [TaskItem]) -> OverviewCard {
        let checkIns = goals.flatMap { $0.checkIns ?? [] }.filter { $0.deletedAt == nil }.map(\.createdAt)
        return OverviewCard.goals(
            openCount: active.count, reachedCount: reachedCount(active), hasGoals: !goals.isEmpty,
            checkInDates: checkIns, now: .now, firstWeekday: firstWeekday
        )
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
        .listRowBackground(Color.clear)
        .listRowSeparator(.hidden)
        .listRowInsets(EdgeInsets(top: 4, leading: 16, bottom: 4, trailing: 16))
    }
}

/// The ink strip at the top of the Goals tab: this week's check-ins and, in lime, how many
/// goals reached their total. One VoiceOver element.
private struct WeekBlock: View {
    let card: OverviewCard
    let reached: Int

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(card.title)
                    .font(.caption)
                    .opacity(0.75)
                Text(card.headline.hasPrefix("打卡") ? "\(card.headline) 🔥" : card.headline)
                    .font(.title2.weight(.black))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if reached > 0 {
                Text("\(reached) 个已达成")
                    .font(.footnote.weight(.heavy))
                    .foregroundStyle(Color(light: ColorTokens.Light.goalInk, dark: ColorTokens.Light.goalInk))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Color.goalLime, in: RoundedRectangle(cornerRadius: 14))
            }
        }
        .foregroundStyle(Color.goalPage)
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .background(Color.goalInk, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(card.spoken)
        .accessibilityIdentifier("goalsHero")
        .listRowBackground(Color.clear)
        .listRowSeparator(.hidden)
        .listRowInsets(EdgeInsets(top: 4, leading: 13, bottom: 8, trailing: 13))
    }
}

/// "新目标" above the tab bar, in the thumb zone: ink in light mode, lime in dark.
private struct NewGoalCapsule: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: "plus")
                    .font(.caption.weight(.black))
                    .foregroundStyle(Color(light: ColorTokens.Light.goalInk, dark: ColorTokens.Light.goalLime))
                    .frame(width: 22, height: 22)
                    .background(Color(light: ColorTokens.Light.goalLime, dark: ColorTokens.Light.goalInk), in: Circle())
                Text("新目标")
                    .font(.body.weight(.heavy))
            }
            .foregroundStyle(Color.onGoalAction)
            .padding(.leading, 14)
            .padding(.trailing, 20)
            .frame(minHeight: 46)
            .background(Color.goalAction, in: Capsule())
            .shadow(color: Color(red: 24 / 255, green: 32 / 255, blue: 26 / 255).opacity(0.35), radius: 12, y: 10)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("新目标")
        .accessibilityIdentifier("addGoal")
    }
}

extension TaskItem {
    /// Progress for a goal row: check-in total for counters, checked items for checklists.
    var goalProgress: GoalProgress {
        switch goalType {
        case .checklist: GoalProgress(SubtaskRules.progress(subtasks ?? []))
        case .counter, nil:
            GoalProgress(done: CheckInRules.total(checkIns ?? []), total: goalTarget ?? 0, unit: goalUnit)
        }
    }
}

/// A goal card: the name with its action (quick check-in for counters, a "清单" tag for
/// checklists), a progress bar, then "45/100" and what is left. Tapping the card opens the
/// goal. A counter at its total gets a green card and a finish banner.
struct GoalRow: View {
    let goal: TaskItem
    let onOpen: () -> Void
    /// Checks in the last amount right away.
    let onQuickCheckIn: (Int) -> Void
    /// Opens the amount sheet.
    let onCheckIn: () -> Void
    /// Set when a counter goal reached its total: finishes it from the row.
    var onComplete: (() -> Void)?

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.colorSchemeContrast) private var contrast

    private var finished: Bool { goal.status == .completed }
    private var showsQuickCheckIn: Bool { goal.goalType == .counter && goal.isActiveOpen }

    var body: some View {
        let large = dynamicTypeSize.isAccessibilitySize
        let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)
        VStack(alignment: .leading, spacing: 10) {
            if large {
                info(reservesTrailing: false)
                if showsQuickCheckIn { quickButton }
            } else {
                info(reservesTrailing: showsQuickCheckIn)
                    .overlay(alignment: .topTrailing) {
                        if showsQuickCheckIn { quickButton.padding(.top, -10).padding(.trailing, -6) }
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
                .padding(.top, 10)
                .overlay(alignment: .top) {
                    Line().stroke(Color.brandTint, style: StrokeStyle(lineWidth: 1, dash: [4, 3])).frame(height: 1)
                }
            }
        }
        .padding(14)
        .background(background, in: shape)
        .overlay {
            if contrast == .increased { shape.strokeBorder(Color.textSecondary, lineWidth: 1) }
        }
        .shadow(color: finished ? .clear : Color(red: 40 / 255, green: 70 / 255, blue: 30 / 255).opacity(0.12), radius: 9, y: 6)
        .contentShape(shape)
        .onTapGesture(perform: onOpen)
    }

    private var background: AnyShapeStyle {
        if finished { return AnyShapeStyle(Color.cardDone) }
        if onComplete != nil {
            return AnyShapeStyle(LinearGradient(colors: [.badgeGoalFill, .card], startPoint: .leading, endPoint: UnitPoint(x: 0.8, y: 0.5)))
        }
        return AnyShapeStyle(Color.card)
    }

    /// Name, bar and numbers as one VoiceOver element that opens the goal.
    private func info(reservesTrailing: Bool) -> some View {
        let progress = goal.goalProgress
        let status = statusText(progress)
        let meta = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
            : AnyLayout(HStackLayout(spacing: 8))
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text(goal.title)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(finished ? Color.textDone : .primary)
                Spacer(minLength: 0)
                if goal.goalType == .checklist {
                    Text("清单")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(Color.brand)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(Color.badgeGoalFill, in: RoundedRectangle(cornerRadius: 6))
                }
            }
            .padding(.trailing, reservesTrailing ? 64 : 0)
            GoalProgressBar(fraction: progress.fraction, height: 8, fill: finished ? .textDone : .brand)
            meta {
                Text(progress.amountText)
                    .font(.footnote.weight(.semibold).monospacedDigit())
                if !dynamicTypeSize.isAccessibilitySize { Spacer(minLength: 0) }
                Text(status)
                    .font(.footnote.monospacedDigit())
                    .foregroundStyle(onComplete != nil ? Color.brand : Color.textSecondary)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(goal.title)
        .accessibilityValue("\(progress.accessibilityText)，\(status)")
        .accessibilityHint("打开目标详情")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction(.default, onOpen)
        .accessibilityIdentifier("goalRow")
    }

    /// "还差 55", "已达成", "超出 1", or the finish date of a completed goal.
    private func statusText(_ progress: GoalProgress) -> String {
        if finished, let completedAt = goal.completedAt {
            return "\(CalendarFormat.shortDate(completedAt))完成"
        }
        return progress.statusText
    }

    private var quickButton: some View {
        QuickCheckInButton(
            amount: CheckInRules.defaultAmount(goal.checkIns ?? []),
            unit: goal.goalUnit,
            onCheckIn: onQuickCheckIn,
            onLongPress: onCheckIn
        )
    }
}

/// A horizontal line for the dashed divider above the finish banner.
private struct Line: Shape {
    func path(in rect: CGRect) -> Path {
        Path { $0.move(to: .zero); $0.addLine(to: CGPoint(x: rect.width, y: 0)) }
    }
}

/// "+N": a tap checks in N (the last amount), a long press opens the amount sheet.
/// VoiceOver gets the sheet as a custom action, since it cannot long press.
struct QuickCheckInButton: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let amount: Int
    var unit: String?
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
            // One composed gesture: the long press is tried first and, released early, falls
            // back to the tap. High priority so the card's own tap (open detail) never wins.
            // Separate tap and long-press gestures sometimes missed the long press, and a
            // Button with a simultaneous long press sometimes swallowed the next tap.
            .highPriorityGesture(
                LongPressGesture(minimumDuration: 0.4)
                    .onEnded { _ in onLongPress() }
                    .exclusively(before: TapGesture().onEnded {
                        taps += 1
                        onCheckIn(amount)
                    })
            )
            .accessibilityElement(children: .ignore)
            .accessibilityAddTraits(.isButton)
            .accessibilityLabel("打卡 \(CheckInRules.quantity(amount, unit: unit))")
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
    var fill: Color = .accentColor

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.brandTint)
                Capsule().fill(fill)
                    .frame(width: proxy.size.width * fraction)
            }
            .animation(reduceMotion ? nil : .easeOut(duration: 0.5), value: fraction)
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }
}

/// One of the two goal types in the new goal sheet: icon, name, one line and an example,
/// so the choice does not hinge on the words 计数 / 清单.
private struct TypeCard: View {
    let icon: String
    let title: String
    let detail: String
    let example: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        Button(action: action) {
            VStack(alignment: .leading, spacing: 3) {
                Image(systemName: icon)
                    .font(.title3)
                    .foregroundStyle(Color.brand)
                Text(title)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.primary)
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(Color.textSecondary)
                Text(example)
                    .font(.caption)
                    .foregroundStyle(Color.textSecondary)
            }
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .padding(12)
            .background(isSelected ? Color.badgeGoalFill : Color.card, in: shape)
            .overlay { shape.strokeBorder(isSelected ? Color.brand : Color.surfaceChip, lineWidth: 1.5) }
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// Name, type (locked after creation), and the target for counter goals.
struct NewGoalSheet: View {
    @Environment(\.dismiss) private var dismiss
    let onCreate: (_ name: String, _ type: GoalType, _ target: String, _ unit: String) -> Void

    @State private var name = ""
    @State private var type: GoalType = .counter
    @State private var target = ""
    @State private var unit = ""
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
                    HStack(alignment: .top, spacing: 8) {
                        TypeCard(
                            icon: "plus.circle", title: "累计数量", detail: "每次打卡加一个数",
                            example: "例：读书、跑步公里数", isSelected: type == .counter
                        ) { type = .counter }
                        .accessibilityIdentifier("goalType.counter")
                        TypeCard(
                            icon: "checklist", title: "完成检查项", detail: "逐项勾掉",
                            example: "例：搬家准备、旅行清单", isSelected: type == .checklist
                        ) { type = .checklist }
                        .accessibilityIdentifier("goalType.checklist")
                    }
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                } header: {
                    Text("怎么算进度")
                } footer: {
                    Text("创建后不能修改类型")
                }
                if type == .counter {
                    Section {
                        HStack {
                            TextField("正整数", text: $target)
                                .keyboardType(.numberPad)
                                .accessibilityIdentifier("goalTargetField")
                            Divider()
                            TextField("单位，可不填", text: $unit)
                                .accessibilityLabel("单位")
                                .accessibilityIdentifier("goalUnitField")
                                .onChange(of: unit) { _, new in if new.count > 4 { unit = String(new.prefix(4)) } }
                        }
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
                        onCreate(name, type, target, unit)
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
