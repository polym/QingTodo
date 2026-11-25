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
    /// The new goal sheet's starting values; set to present it.
    @State private var newGoal: GoalDraft?
    @State private var isSettingsPresented = false
    @State private var feedback = CompletionFeedback()
    @State private var detailGoal: TaskItem?
    @State private var checkInGoal: TaskItem?
    /// A just-created checklist goal, opened once the new goal sheet has closed.
    @State private var createdChecklist: TaskItem?
    /// The goal being dragged to a new place.
    @State private var draggingGoal: TaskItem?

    var body: some View {
        let active = GoalRules.active(goals)
        let completed = GoalRules.completed(goals)
        let shown = segment == .active ? active : completed

        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    WeekBlock(card: overview(active: active), reached: reachedCount(active))
                    if goals.isEmpty {
                        GoalExamples { newGoal = $0 }
                    } else if segment == .completed && completed.isEmpty {
                        Text("完成的目标会出现在这里")
                            .font(.subheadline)
                            .foregroundStyle(Color.goalInkSecondary)
                            .padding(.horizontal, 4)
                    }
                    GoalGrid(goals: shown) { goal in
                        GoalTile(
                            goal: goal,
                            color: goal.goalColor,
                            onOpen: { detailGoal = goal },
                            onQuickCheckIn: { feedback.checkIn(goal, amount: $0, in: context) },
                            onCheckIn: { checkInGoal = goal },
                            // Only goals in progress have a user order; finished ones sort by date.
                            interactions: GoalTileInteractions(
                                goal: goal, goals: shown, dragging: $draggingGoal, canReorder: segment == .active
                            )
                        )
                    }
                }
                .padding(.horizontal, 13)
                .padding(.top, 4)
                .padding(.bottom, 16)
            }
            .pageBackground()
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
                    NewGoalCapsule { newGoal = GoalDraft(color: GoalPalette.defaultColor(existingGoalCount: goals.count)) }
                        .padding(.bottom, 10)
                }
            }
            .sheet(item: $newGoal, onDismiss: openCreatedChecklist) { draft in
                NewGoalSheet(draft: draft) { made in
                    let goal = try? TaskStore.addGoal(
                        named: made.name, type: made.type, targetInput: made.target, unitInput: made.unit,
                        color: made.color, icon: made.icon, measure: made.measure, in: context
                    )
                    if made.type == .checklist { createdChecklist = goal }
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
            openCount: active.count, hasGoals: !goals.isEmpty,
            checkInDates: checkIns, now: .now, firstWeekday: firstWeekday
        )
    }

    private func openCreatedChecklist() {
        guard let goal = createdChecklist else { return }
        createdChecklist = nil
        detailGoal = goal
    }

}

/// The paper block at the top of the Goals tab: this week's check-ins as a big number and a
/// status tag with how many goals reached their total. One VoiceOver element.
private struct WeekBlock: View {
    let card: OverviewCard
    let reached: Int

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(card.title)
                    .font(.caption)
                    .foregroundStyle(Color.goalInkSecondary)
                OverviewHeadline(number: card.number, unit: card.unit, headline: card.headline)
                if let detail = card.detail {
                    Text(detail).font(.caption).foregroundStyle(Color.goalInkSecondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if reached > 0 {
                StatusTag(text: "🏅 \(reached) 个已达成")
            }
        }
        .foregroundStyle(Color.goalInk)
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .paperCard(cornerRadius: 20)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(reached > 0 ? "\(card.spoken)，\(reached) 个已达成" : card.spoken)
        .accessibilityIdentifier("goalsHero")
    }
}

/// "新目标" above the tab bar, in the thumb zone: the orange primary capsule.
private struct NewGoalCapsule: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: "plus")
                    .font(.caption.weight(.black))
                    .foregroundStyle(Color.onGoalAction)
                    .frame(width: 22, height: 22)
                    .background(Color.white.opacity(0.35), in: Circle())
                Text("新目标")
                    .font(.body.weight(.heavy))
            }
            .foregroundStyle(Color.onGoalAction)
            .padding(.leading, 14)
            .padding(.trailing, 20)
            .frame(minHeight: 46)
            .background(.actionFill, in: Capsule())
            .shadow(color: Color.goalAction.opacity(0.35), radius: 12, y: 8)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("新目标")
        .accessibilityIdentifier("addGoal")
    }
}

extension TaskItem {
    /// Whether the goal's tile spans the whole row; the user picks it from the tile's menu.
    var isWideTile: Bool { goalTileWide ?? (goalType == .checklist) }

    /// The goal's tile color. Goals made before colors existed get one by creation order
    /// among the goals not in the trash; it is only shown, never stored.
    // ponytail: scans the goals list per call, fine for a handful of goals.
    var goalColor: GoalColor {
        let goals = (list?.tasks ?? []).filter { $0.isGoal && $0.deletedAt == nil }.sorted { $0.createdAt < $1.createdAt }
        return GoalPalette.displayColor(stored: goalColorRaw, creationIndex: goals.firstIndex { $0.id == id } ?? 0)
    }

    /// Progress for a goal row: check-in total for counters, checked items for checklists.
    var goalProgress: GoalProgress {
        switch goalType {
        case .checklist: GoalProgress(SubtaskRules.progress(subtasks ?? []))
        case .counter, nil:
            GoalProgress(done: CheckInRules.total(checkIns ?? []), total: goalTarget ?? 0, unit: goalUnit)
        }
    }
}

/// Long-press menu (tile width, move forward / back for VoiceOver) and, for goals in progress,
/// home-screen style drag: tiles move as the dragged one passes over them.
struct GoalTileInteractions: ViewModifier {
    let goal: TaskItem
    let goals: [TaskItem]
    @Binding var dragging: TaskItem?
    let canReorder: Bool

    func body(content: Content) -> some View {
        let menu = content.contextMenu {
            Button(goal.isWideTile ? "改成半宽" : "改成整行",
                   systemImage: goal.isWideTile ? "square.split.2x1" : "rectangle") {
                withAnimation { goal.goalTileWide = !goal.isWideTile }
            }
            if canReorder, let index = goals.firstIndex(where: { $0.id == goal.id }) {
                if index > 0 {
                    Button("向前移动", systemImage: "arrow.left") { move(to: goals[index - 1]) }
                }
                if index < goals.count - 1 {
                    Button("向后移动", systemImage: "arrow.right") { move(to: goals[index + 1]) }
                }
            }
        }
        if canReorder {
            menu
                .onDrag {
                    dragging = goal
                    return NSItemProvider(object: goal.id.uuidString as NSString)
                }
                .onDrop(of: [.text], delegate: GoalDropDelegate(target: goal, goals: goals, dragging: $dragging))
        } else {
            menu
        }
    }

    private func move(to target: TaskItem) {
        withAnimation(.snappy) { TaskStore.moveGoal(goal, to: target, in: goals) }
    }
}

private struct GoalDropDelegate: DropDelegate {
    let target: TaskItem
    let goals: [TaskItem]
    @Binding var dragging: TaskItem?

    func dropEntered(info: DropInfo) {
        guard let dragging, dragging.id != target.id else { return }
        withAnimation(.snappy) { TaskStore.moveGoal(dragging, to: target, in: goals) }
    }

    func dropUpdated(info: DropInfo) -> DropProposal? { DropProposal(operation: .move) }

    func performDrop(info: DropInfo) -> Bool {
        dragging = nil
        return true
    }
}

/// Two columns of tiles; wide tiles take a whole row. One column at accessibility sizes.
/// Rows are built by hand because a lazy grid cannot span a tile over two columns.
private struct GoalGrid<Tile: View>: View {
    let goals: [TaskItem]
    @ViewBuilder let tile: (TaskItem) -> Tile
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        LazyVStack(spacing: 10) {
            ForEach(rows, id: \.self) { row in
                HStack(alignment: .top, spacing: 10) {
                    ForEach(row, id: \.self) { id in
                        if let goal = goals.first(where: { $0.id == id }) { tile(goal) }
                    }
                    if row.count == 1, !isWide(row[0]), !dynamicTypeSize.isAccessibilitySize {
                        Color.clear.frame(maxWidth: .infinity)
                    }
                }
                // Lets the tiles' maxHeight match the taller one instead of the screen.
                .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func isWide(_ id: UUID) -> Bool {
        goals.first { $0.id == id }?.isWideTile ?? false
    }

    /// Pairs of half tiles in order; a wide tile closes the open pair and stands alone.
    private var rows: [[UUID]] {
        if dynamicTypeSize.isAccessibilitySize { return goals.map { [$0.id] } }
        var rows: [[UUID]] = []
        var pending: [UUID] = []
        for goal in goals {
            if goal.isWideTile {
                if !pending.isEmpty { rows.append(pending); pending = [] }
                rows.append([goal.id])
            } else {
                pending.append(goal.id)
                if pending.count == 2 { rows.append(pending); pending = [] }
            }
        }
        if !pending.isEmpty { rows.append(pending) }
        return rows
    }
}

/// A goal's tile (palette DESIGN.md goal-tile): icon and name, the count in large rounded
/// digits, a full-width bar, then what is left and this week's gain next to the +N button.
/// A reached counter gets a 已达成 tag; finished goals fade and show their finish date.
/// Tapping the tile opens the goal.
struct GoalTile: View {
    let goal: TaskItem
    let color: GoalColor
    let onOpen: () -> Void
    let onQuickCheckIn: (Int) -> Void
    let onCheckIn: () -> Void
    let interactions: GoalTileInteractions

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(FocusController.self) private var focus
    @AppStorage("firstWeekday") private var firstWeekday = 2
    /// Bumped on each quick check-in so the whole tile bounces.
    @State private var bumps = 0

    private var finished: Bool { goal.status == .completed }
    private var isChecklist: Bool { goal.goalType == .checklist }
    /// "+N" for counters, ▶ for focus goals.
    private var showsQuickCheckIn: Bool { !isChecklist && goal.isActiveOpen }
    private var large: Bool { dynamicTypeSize.isAccessibilitySize }

    var body: some View {
        let progress = goal.goalProgress
        let status = tileStatus(progress)
        VStack(alignment: .leading, spacing: 6) {
            info(progress, status)
            footer(status)
        }
        // Tiles in a row stretch to the tallest one.
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(12)
        .paperCard(cornerRadius: 18)
        .overlay(alignment: .topTrailing) {
            if status?.isReached == true {
                StatusTag(text: "🏅 已达成").padding(8).accessibilityHidden(true)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture(perform: onOpen)
        .modifier(interactions)
        // Above the menu and drag, so a long press on "+N" still opens the amount sheet.
        .overlay(alignment: .bottomTrailing) {
            if showsQuickCheckIn && !large { quickButton(status).padding(4) }
        }
        .opacity(finished ? 0.6 : 1)
        .phaseAnimator([false, true], trigger: bumps) { content, pressed in
            content.scaleEffect(pressed && !reduceMotion ? 0.95 : 1)
        } animation: { _ in .spring(response: 0.2, dampingFraction: 0.6) }
    }

    /// Counters (not finished, not checklists) get what is left and this week's gain.
    private func tileStatus(_ progress: GoalProgress) -> GoalTileStatus? {
        guard !isChecklist, !finished else { return nil }
        let checkIns = (goal.checkIns ?? []).filter { $0.deletedAt == nil }.map { (date: $0.createdAt, amount: $0.amount) }
        return GoalTileStatus(progress: progress, checkIns: checkIns, now: .now, firstWeekday: firstWeekday)
    }

    /// Name, numbers, bar and status as one VoiceOver element that opens the goal.
    private func info(_ progress: GoalProgress, _ status: GoalTileStatus?) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                if let icon = goal.goalIcon {
                    Text(icon)
                        .font(.footnote)
                        .frame(width: 24, height: 24)
                        .background(Color.accentSoft, in: Circle())
                }
                Text(goal.title)
                    .font(.subheadline.weight(.bold))
                    .lineLimit(large ? nil : 1)
            }
            // Room for the 已达成 tag in the top corner.
            .padding(.trailing, status?.isReached == true && !large ? 72 : 0)
            (Text("\(progress.done)")
                .font(.system(size: 26, weight: .black, design: .rounded).monospacedDigit())
            + Text(" / \(CheckInRules.quantity(progress.total, unit: progress.unit))")
                .font(.caption.weight(.semibold))
                .foregroundColor(.goalInkSecondary))
            GoalProgressBar(fraction: progress.fraction, height: 8, fill: .goalAction, track: .barTrack)
        }
        .foregroundStyle(Color.goalInk)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(([progress.accessibilityText, status?.isReached == true ? "已达成" : remainingText(progress, status)]
            + [status?.second].compactMap { $0 }).joined(separator: "，"))
        .accessibilityHint("打开目标详情")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction(.default, onOpen)
        .accessibilityIdentifier("goalRow")
    }

    /// What is left and this week's gain, with +N or ▶ on the right (below at large sizes).
    private func footer(_ status: GoalTileStatus?) -> some View {
        let progress = goal.goalProgress
        let text = VStack(alignment: .leading, spacing: 1) {
            Text(remainingText(progress, status))
                .fontWeight(status?.isNear == true ? .heavy : .medium)
                .foregroundStyle(status?.isNear == true ? Color.accentText : Color.goalInkSecondary)
            if let second = status?.second {
                Text(second).foregroundStyle(Color.goalInkSecondary)
            }
        }
        .font(.caption)
        .accessibilityHidden(true)
        return Group {
            if large {
                VStack(alignment: .leading, spacing: 6) {
                    text
                    if showsQuickCheckIn { quickButton(status) }
                }
            } else {
                // The button is an overlay on the tile (see body); keep its room free.
                // The running countdown is wider than "+N" or ▶.
                text
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.trailing, showsQuickCheckIn ? (focus.isFocusing(on: goal.id) ? 76 : 48) : 0)
            }
        }
    }

    private var title: String {
        [goal.goalIcon, goal.title].compactMap { $0 }.joined(separator: " ")
    }

    /// "还差 55 页", "做到了", "还差 4 项 · 清单", or the finish date of a completed goal.
    private func remainingText(_ progress: GoalProgress, _ status: GoalTileStatus?) -> String {
        if finished, let completedAt = goal.completedAt {
            return "\(CalendarFormat.shortDate(completedAt))完成"
        }
        if isChecklist { return "\(progress.statusText) · 清单" }
        if goal.isFocusGoal, progress.done < progress.total,
           let left = FocusRules.remainingText(minutesLeft: progress.total - progress.done, focusMinutes: focus.config.focusMinutes) {
            return left
        }
        return status?.remaining ?? progress.statusText
    }

    @ViewBuilder private func quickButton(_ status: GoalTileStatus?) -> some View {
        if goal.isFocusGoal {
            GoalFocusButton(goal: goal)
        } else {
            counterButton(checkedToday: status?.isCheckedToday ?? false)
        }
    }

    private func counterButton(checkedToday: Bool) -> some View {
        QuickCheckInButton(
            amount: CheckInRules.defaultAmount(goal.checkIns ?? []),
            unit: goal.goalUnit,
            checkedToday: checkedToday,
            onCheckIn: {
                bumps += 1
                onQuickCheckIn($0)
            },
            onLongPress: onCheckIn
        )
    }
}

/// Shown when there are no goals: three dashed sample tiles that open the new goal sheet.
private struct GoalExamples: View {
    let onPick: (GoalDraft) -> Void

    private static let samples: [GoalDraft] = [
        GoalDraft(name: "读完 12 本书", target: "12", unit: "本", color: .mint, icon: "📚"),
        GoalDraft(name: "跑 100 公里", target: "100", unit: "公里", color: .peach, icon: "🏃"),
        GoalDraft(name: "每天 8 杯水", target: "8", unit: "杯", color: .sky, icon: "💧"),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("从一个小目标开始").font(.footnote.weight(.heavy))
                Spacer()
                Text("点一下就能改").font(.footnote).foregroundStyle(Color.goalInkSecondary)
            }
            .foregroundStyle(Color.goalInk)
            .padding(.horizontal, 4)
            .padding(.top, 4)
            ForEach(Array(Self.samples.enumerated()), id: \.offset) { index, sample in
                Button { onPick(sample) } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("\(sample.icon ?? "") \(sample.name)")
                            .font(.subheadline.weight(.heavy))
                        Text("示例 · 轻点开始")
                            .font(.caption)
                            .foregroundStyle(Color.goalInkSecondary)
                    }
                    .foregroundStyle(Color.goalInk)
                    .frame(maxWidth: .infinity, minHeight: 64, alignment: .leading)
                    .padding(13)
                    .background(Color.goal(sample.color).opacity(0.75), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .strokeBorder(Color.goalInk.opacity(0.25), style: StrokeStyle(lineWidth: 2, dash: [6, 4]))
                    }
                }
                .buttonStyle(.plain)
                .accessibilityLabel("示例：\(sample.name)")
                .accessibilityHint("新建这个目标")
                .accessibilityIdentifier("goalExample.\(index)")
            }
        }
    }
}

/// ▶ on a focus goal's tile: opens the focus page for the goal, or shows the countdown while
/// the goal is being focused on.
struct GoalFocusButton: View {
    let goal: TaskItem
    @Environment(FocusController.self) private var focus

    var body: some View {
        let running = focus.isFocusing(on: goal.id)
        Button { focus.open(FocusTarget(kind: .goal, id: goal.id)) } label: {
            Group {
                if running {
                    FocusCountdown().font(.subheadline.weight(.heavy))
                } else {
                    Image(systemName: "play.fill").font(.subheadline.weight(.heavy))
                }
            }
            .foregroundStyle(Color.accentText)
            .padding(.horizontal, 10)
            .frame(minWidth: 40, minHeight: 30)
            .background(Color.card, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay { RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Color.goalAction, lineWidth: 1.5) }
            .opacity(focus.isBusy && !running ? 0.5 : 1)
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(running ? "回到专注：\(goal.title)" : "开始专注：\(goal.title)")
        .accessibilityIdentifier("goalFocus")
    }
}

/// "+N": a tap checks in N (the last amount), a long press opens the amount sheet.
/// VoiceOver gets the sheet as a custom action, since it cannot long press.
struct QuickCheckInButton: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let amount: Int
    var unit: String?
    /// Shows a gray check after today's check-in; a tap still checks in again.
    var checkedToday = false
    let onCheckIn: (Int) -> Void
    let onLongPress: () -> Void

    @State private var taps = 0

    var body: some View {
        Text(checkedToday ? "✓" : "+\(amount)")
            .font(.subheadline.weight(.heavy).monospacedDigit())
            .foregroundStyle(checkedToday ? Color.goalInkSecondary : Color.accentText)
            .padding(.horizontal, 10)
            .frame(minWidth: 40, minHeight: 30)
            .background(checkedToday ? Color.surfaceChip : Color.card, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay {
                if !checkedToday {
                    RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Color.goalAction, lineWidth: 1.5)
                }
            }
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
            .accessibilityLabel(checkedToday ? "今天已打卡，再打卡 \(CheckInRules.quantity(amount, unit: unit))" : "打卡 \(CheckInRules.quantity(amount, unit: unit))")
            .accessibilityAction { onCheckIn(amount) }
            .accessibilityAction(named: "输入数量", onLongPress)
            .accessibilityIdentifier("quickCheckIn")
    }

    /// "+N" rising out of the button after each tap; skipped under Reduce Motion.
    @ViewBuilder private var floatingAmount: some View {
        if taps > 0 && !reduceMotion {
            Text("+\(amount)")
                .font(.subheadline.weight(.heavy).monospacedDigit())
                .foregroundStyle(Color.goalInk)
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
    var track: Color = .brandTint

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(track)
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

/// What the new goal sheet starts with and hands back: blank from the capsule, filled in
/// from an example tile.
struct GoalDraft: Identifiable {
    let id = UUID()
    var name = ""
    var type: GoalType = .counter
    /// `.focus` is the "专注时长" card: a counter in minutes, checked in by finished focus.
    var measure: GoalMeasure = .manual
    var target = ""
    var unit = ""
    var color: GoalColor
    var icon: String?
}

/// 6 × 3 emoji grid; tapping the selected one clears it (no icon).
struct GoalIconPicker: View {
    @Binding var selection: String?
    let color: GoalColor

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 6), spacing: 8) {
            ForEach(Array(GoalPalette.icons.enumerated()), id: \.offset) { index, icon in
                let selected = selection == icon
                Button { selection = selected ? nil : icon } label: {
                    Text(icon)
                        .font(.title3)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(selected ? Color.accentSoft : Color.surfaceChip, in: RoundedRectangle(cornerRadius: 14))
                        .overlay {
                            if selected { RoundedRectangle(cornerRadius: 14).strokeBorder(Color.goalInk, lineWidth: 2) }
                        }
                }
                .buttonStyle(.plain)
                .accessibilityLabel(icon)
                .accessibilityAddTraits(selected ? .isSelected : [])
                .accessibilityIdentifier("goalIcon.\(index)")
            }
        }
    }
}

/// Preview tile, name, type (locked after creation), the total and unit for counter goals,
/// then color and icon. The fields Create needs come first so they fit the first screen.
struct NewGoalSheet: View {
    @Environment(\.dismiss) private var dismiss
    let onCreate: (GoalDraft) -> Void

    @State private var draft: GoalDraft
    @FocusState private var nameFocused: Bool
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(FocusController.self) private var focus
    private var focusMinutes: Int { focus.config.focusMinutes }
    private var isFocus: Bool { draft.type == .counter && draft.measure == .focus }

    /// Rows that show their own rounded card on a clear background. Zero insets put the card
    /// flush with the row, and the form's rounded row clip (larger radius than the card's)
    /// cut the card's corners and border; a few points keep it clear of that clip.
    private static let clearRowInsets = EdgeInsets(top: 4, leading: 4, bottom: 4, trailing: 4)

    init(draft: GoalDraft, onCreate: @escaping (GoalDraft) -> Void) {
        _draft = State(initialValue: draft)
        self.onCreate = onCreate
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    preview
                        .listRowInsets(Self.clearRowInsets)
                        .listRowBackground(Color.clear)
                }
                Section("名称") {
                    TextField("目标名称", text: $draft.name)
                        .focused($nameFocused)
                        .accessibilityIdentifier("goalNameField")
                }
                Section {
                    let layout = dynamicTypeSize.isAccessibilitySize
                        ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(alignment: .top, spacing: 8))
                    layout {
                        TypeCard(
                            icon: "plus.circle", title: "累计数量", detail: "每次打卡加一个数",
                            example: "例：读书、跑步", isSelected: draft.type == .counter && !isFocus
                        ) { draft.type = .counter; draft.measure = .manual }
                        .accessibilityIdentifier("goalType.counter")
                        TypeCard(
                            icon: "checklist", title: "完成检查项", detail: "逐项勾掉",
                            example: "例：搬家、旅行清单", isSelected: draft.type == .checklist
                        ) { draft.type = .checklist; draft.measure = .manual }
                        .accessibilityIdentifier("goalType.checklist")
                        TypeCard(
                            icon: "timer", title: "专注时长", detail: "做番茄自动累计",
                            example: "例：学英语、练琴", isSelected: isFocus
                        ) { draft.type = .counter; draft.measure = .focus }
                        .accessibilityIdentifier("goalType.focus")
                    }
                    .listRowInsets(Self.clearRowInsets)
                    .listRowBackground(Color.clear)
                } header: {
                    Text("怎么算进度")
                } footer: {
                    Text("创建后不能修改类型")
                }
                if draft.type == .counter {
                    Section {
                        HStack {
                            TextField("正整数", text: $draft.target)
                                .keyboardType(.numberPad)
                                .accessibilityIdentifier("goalTargetField")
                            Divider()
                            if isFocus {
                                Text(GoalMeasure.focusUnit).foregroundStyle(Color.textSecondary)
                            } else {
                                TextField("单位，可不填", text: $draft.unit)
                                    .accessibilityLabel("单位")
                                    .accessibilityIdentifier("goalUnitField")
                                    .onChange(of: draft.unit) { _, new in if new.count > 4 { draft.unit = String(new.prefix(4)) } }
                            }
                        }
                    } header: {
                        Text("总数")
                    } footer: {
                        if isFocus {
                            Text(focusFooter)
                        } else {
                            Text("每次打卡可以输入数量，超过总数后还能继续打卡")
                        }
                    }
                }
                // The icon has a default (none), so it comes after the fields Create needs.
                Section {
                    GoalIconPicker(selection: $draft.icon, color: draft.color)
                } header: {
                    Text("图标 · 可以不选")
                }
            }
            .navigationTitle("新目标")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("创建") {
                        onCreate(draft)
                        dismiss()
                    }
                    .disabled(!GoalRules.canCreate(name: draft.name, type: draft.type, targetInput: draft.target))
                    .accessibilityIdentifier("createGoal")
                }
            }
            .onAppear { nameFocused = true }
        }
        .presentationDetents([.large])
    }

    /// "约 24 个番茄。每完成一个番茄自动 +25 分钟，没开计时的练习可以补记".
    private var focusFooter: String {
        let tomatoes = FocusRules.remainingText(minutesLeft: GoalRules.target(from: draft.target) ?? 0, focusMinutes: focusMinutes)?
            .replacingOccurrences(of: "还差", with: "") ?? ""
        return "\(tomatoes.isEmpty ? "" : "\(tomatoes)。")每完成一个番茄自动 +\(focusMinutes) 分钟，没开计时的练习可以补记"
    }

    /// One row in the goal's color: icon, name and "0 / total".
    private var preview: some View {
        let name = GoalRules.name(from: draft.name) ?? "目标名称"
        let total = draft.type == .counter
            ? "0 / \(CheckInRules.quantity(GoalRules.target(from: draft.target) ?? 0, unit: isFocus ? GoalMeasure.focusUnit : GoalRules.unit(from: draft.unit)))"
            : "完成检查项"
        return HStack(spacing: 10) {
            if let icon = draft.icon { Text(icon).font(.title) }
            VStack(alignment: .leading, spacing: 2) {
                Text(name).font(.headline.weight(.heavy))
                Text(total).font(.caption).foregroundStyle(Color.goalInkSecondary)
            }
            Spacer(minLength: 0)
        }
        .foregroundStyle(Color.goalInk)
        .padding(14)
        .background(Color.goal(draft.color), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("预览：\(name)")
    }
}
