import QingCore
import SwiftData
import SwiftUI

/// Goal detail: a large progress block, then the check-in log (counter goals) or the
/// checklist items (checklist goals). Open counter goals check in from a bar at the bottom;
/// "···" opens the edit panel.
struct GoalDetailView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    let goal: TaskItem
    /// Deletes the goal on the presenting page, which shows the undo toast after the pop.
    let onDelete: (TaskItem) -> Void

    @State private var feedback = CompletionFeedback()
    @State private var isCheckInPresented = false
    @State private var isEditing = false
    @State private var movingCheckIn: GoalCheckIn?
    /// The check-in just moved, tinted for a moment after the list scrolls to it.
    @State private var highlightedCheckIn: UUID?
    /// Set by a successful move; revealed when the time sheet has closed.
    @State private var movedCheckIn: UUID?
    @FocusState private var itemFocus: UUID?

    var body: some View {
        let progress = goal.goalProgress
        ScrollViewReader { proxy in
            List {
                Section {
                    if goal.goalType == .checklist {
                        // Checklist items own the page; the progress shrinks to one strip.
                        ChecklistStrip(progress: progress)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 12)
                            .paperCard(cornerRadius: 20)
                            .listRowInsets(EdgeInsets(top: 4, leading: 16, bottom: 4, trailing: 16))
                            .listRowBackground(Color.clear)
                    } else {
                        VStack(alignment: .leading, spacing: 12) {
                            GoalHero(goal: goal, progress: progress)
                            if let pace = CheckInRules.pace(goal.checkIns ?? [], target: progress.total, isOpen: goal.isActiveOpen, now: .now) {
                                PaceTiles(pace: pace, unit: goal.goalUnit)
                            }
                        }
                        .padding(18)
                        .paperCard(cornerRadius: 24)
                        .listRowInsets(EdgeInsets(top: 4, leading: 16, bottom: 4, trailing: 16))
                        .listRowBackground(Color.clear)
                    }
                }
                if goal.goalType == .counter, !(goal.checkIns ?? []).filter({ $0.deletedAt == nil }).isEmpty {
                    Section {
                        WeekChart(days: CheckInRules.dailyTotals(goal.checkIns ?? [], now: .now), unit: goal.goalUnit, color: goal.goalColor)
                    }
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
                    ForEach(CheckInRules.logByDay(goal.checkIns ?? []), id: \.day) { group in
                        Section {
                            ForEach(group.entries, id: \.record.id) { entry in
                                let movable = CheckInRules.canMoveTime(entry.record, measure: goal.goalMeasure)
                                Group {
                                    if movable {
                                        let row = CheckInLogRow(entry: entry, isMovable: true)
                                        Button { movingCheckIn = entry.record } label: {
                                            row.contentShape(Rectangle())
                                        }
                                        .buttonStyle(.plain)
                                        .accessibilityLabel(row.spokenLabel)
                                        .accessibilityIdentifier("checkInLogRow")
                                    } else {
                                        CheckInLogRow(entry: entry, isMovable: false)
                                    }
                                }
                                .id(entry.record.id)
                                .listRowBackground(highlightedCheckIn == entry.record.id ? Color.accentSoft : nil)
                                .swipeActions(edge: .trailing) {
                                    Button("删除", systemImage: "trash", role: .destructive) {
                                        feedback.undo(entry.record, in: context)
                                    }
                                    if movable {
                                        Button("改时间", systemImage: "clock") { movingCheckIn = entry.record }
                                            .tint(.accentColor)
                                            .accessibilityIdentifier("moveCheckInTime")
                                    }
                                }
                            }
                        } header: {
                            HStack {
                                Text(Calendar.current.isDateInToday(group.day) ? "今天" : CalendarFormat.dayTitle(group.day))
                                Spacer()
                                Text("+\(CheckInRules.quantity(group.total, unit: goal.goalUnit))")
                                    .monospacedDigit()
                            }
                            .accessibilityElement(children: .combine)
                            .accessibilityIdentifier("checkInDayHeader")
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .followsSubtaskAdds()
            .pageBackground()
            .navigationTitle(goal.title)
            .navigationBarTitleDisplayMode(.inline)
            .safeAreaInset(edge: .bottom) {
                if goal.canFocusAsGoal {
                    FocusDock(goal: goal) { isCheckInPresented = true }
                } else if goal.goalType == .counter && goal.isActiveOpen {
                    CheckInDock(amount: CheckInRules.defaultAmount(goal.checkIns ?? []), unit: goal.goalUnit, color: goal.goalColor) {
                        feedback.checkIn(goal, amount: $0, in: context)
                    } onOpenSheet: {
                        isCheckInPresented = true
                    }
                }
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        // The panel fades in by itself; skip the cover's slide-up.
                        var transaction = Transaction()
                        transaction.disablesAnimations = true
                        withTransaction(transaction) { isEditing = true }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                    .accessibilityLabel("编辑目标")
                    .accessibilityIdentifier("goalMenu")
                }
            }
            .fullScreenCover(isPresented: $isEditing) {
                GoalEditPanel(goal: goal) { action in
                    switch action {
                    case .complete: feedback.complete(goal: goal, in: context)
                    case .reopen: feedback.reopen(goal, in: context)
                    case .delete:
                        dismiss()
                        onDelete(goal)
                    }
                }
                .presentationBackground(.clear)
            }
            .sheet(isPresented: $isCheckInPresented) {
                CheckInSheet(goal: goal) { feedback.checkIn(goal, amount: $0, in: context) }
            }
            .sheet(item: $movingCheckIn, onDismiss: {
                // Reveal once the sheet is gone; while it animates away it covers the list.
                guard let id = movedCheckIn else { return }
                movedCheckIn = nil
                reveal(id, with: proxy)
            }) { checkIn in
                CheckInTimeSheet(goal: goal, checkIn: checkIn) { date in
                    if feedback.move(checkIn, to: date, in: context) { movedCheckIn = checkIn.id }
                }
            }
            .modifier(UndoToastOverlay(feedback: feedback))
            .modifier(CelebrationOverlay(feedback: feedback))
        }
    }

    /// After a move the row may sit in another day's group: once the list has laid it
    /// out, scroll to it and tint it briefly so the eye can find it.
    private func reveal(_ id: UUID, with proxy: ScrollViewProxy) {
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(50))
            withAnimation {
                proxy.scrollTo(id)
                highlightedCheckIn = id
            }
            try? await Task.sleep(for: .seconds(1))
            withAnimation(.easeOut(duration: 0.6)) {
                if highlightedCheckIn == id { highlightedCheckIn = nil }
            }
        }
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
            Text(goal.goalIcon ?? "🏅")
                .font(.system(size: 54))
                .accessibilityHidden(true)
            Text("\(goal.title) 达成了！")
                .font(.title2.weight(.black))
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)
                .accessibilityFocused($titleFocused)
            Text(CheckInRules.celebrationSubtitle(progress: progress, days: CheckInRules.daysTaken(from: goal.effectiveStart, to: .now)))
                .font(.subheadline)
                .foregroundStyle(Color.goalInkSecondary)
                .padding(.bottom, 10)
            HStack(spacing: 8) {
                button("继续打卡", fill: Color.surfaceChip, text: Color.goalInk, id: "celebrationContinue") { onClose(false) }
                button("完成目标", fill: Color.goalAction, text: Color.onGoalAction, id: "celebrationComplete") { onClose(true) }
            }
        }
        .foregroundStyle(Color.goalInk)
        .padding(24)
        .frame(maxWidth: 360)
        .paperCard(cornerRadius: 30)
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

/// Orange pieces falling for two seconds, then removed so the app goes idle again.
struct Confetti: View {
    @State private var start = Date.now
    @State private var isDone = false
    /// Two colors only: the accent and its light tint (palette DESIGN.md celebration).
    private static let colors: [Color] = [.goalAction, .accentSoft, .goalAction]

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

/// Big numbers and what is left, a thick bar, the percentage and the start (or finish) date.
struct GoalHero: View {
    let goal: TaskItem
    let progress: GoalProgress

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text([goal.goalIcon, goal.title].compactMap { $0 }.joined(separator: " "))
                    .font(.title3.weight(.black))
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text("\(progress.done)")
                        .font(.system(size: 56, weight: .black, design: .rounded).monospacedDigit())
                    Text("/ \(CheckInRules.quantity(progress.total, unit: progress.unit))")
                        .font(.title3.weight(.bold).monospacedDigit())
                        .foregroundStyle(Color.goalInkSecondary)
                }
                .padding(.top, 8)
                Text(progress.statusText)
                    .font(.subheadline.weight(.heavy))
            }
            GoalProgressBar(fraction: progress.fraction, height: 12, fill: .goalAction, track: .barTrack)
            HStack {
                Text("\(Int((progress.fraction * 100).rounded()))%")
                Spacer()
                Text(dateText)
            }
            .font(.caption)
            .foregroundStyle(Color.goalInkSecondary)
        }
        .foregroundStyle(Color.goalInk)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("进度")
        .accessibilityValue("\(progress.accessibilityText)，\(progress.statusText)，\(dateText)")
        .accessibilityIdentifier("goalHero")
    }

    private var dateText: String {
        if goal.status == .completed, let completedAt = goal.completedAt {
            return "\(CalendarFormat.shortDate(completedAt))完成"
        }
        return "\(CalendarFormat.shortDate(goal.effectiveStart))开始"
    }
}

/// Compact progress of a checklist goal: ring, "3 / 7 项" and a bar.
private struct ChecklistStrip: View {
    let progress: GoalProgress

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle().stroke(Color.goalInk.opacity(0.15), lineWidth: 5)
                Circle()
                    .trim(from: 0, to: progress.fraction)
                    .stroke(Color.goalInk, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
            .frame(width: 36, height: 36)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text("\(progress.done)")
                    .font(.title2.weight(.bold).monospacedDigit())
                Text("/ \(progress.total) 项")
                    .font(.subheadline.weight(.medium).monospacedDigit())
                    .foregroundStyle(Color.goalInkSecondary)
            }
            GoalProgressBar(fraction: progress.fraction, height: 8, fill: .goalAction, track: .barTrack)
        }
        .foregroundStyle(Color.goalInk)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("进度")
        .accessibilityValue("\(progress.accessibilityText)，\(progress.statusText)")
        .accessibilityIdentifier("goalHero")
    }
}

/// Bottom bar of an open counter goal: "+N" checks in the last amount, "打卡…" opens the sheet.
private struct CheckInDock: View {
    let amount: Int
    let unit: String?
    let color: GoalColor
    let onCheckIn: (Int) -> Void
    let onOpenSheet: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Button { onCheckIn(amount) } label: {
                Text("+\(amount)")
                    .font(.system(.headline, design: .rounded).weight(.black).monospacedDigit())
                    .foregroundStyle(Color.goalInk)
                    .frame(minWidth: 60, minHeight: 54)
                    .padding(.horizontal, 4)
                    .background(Color.surfaceChip, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("打卡 \(CheckInRules.quantity(amount, unit: unit))")
            .accessibilityIdentifier("dockQuickCheckIn")
            Button(action: onOpenSheet) {
                Text("打卡…")
                    .font(.headline.weight(.black))
                    .foregroundStyle(Color.onGoalAction)
                    .frame(maxWidth: .infinity, minHeight: 54)
                    .background(.actionFill, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .shadow(color: Color.black.opacity(0.25), radius: 10, y: 8)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("输入数量打卡")
            .accessibilityIdentifier("dockCheckIn")
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
    }
}

/// Bottom bar of an open focus goal: "补记" opens the amount sheet for practice done without
/// the timer; the main button opens the focus page, or shows the countdown while it runs.
private struct FocusDock: View {
    let goal: TaskItem
    let onOpenSheet: () -> Void
    @Environment(FocusController.self) private var focus

    var body: some View {
        let running = focus.isFocusing(on: goal.id)
        HStack(spacing: 10) {
            Button(action: onOpenSheet) {
                Text("补记")
                    .font(.headline.weight(.black))
                    .foregroundStyle(Color.goalInk)
                    .frame(minWidth: 76, minHeight: 54)
                    .background(Color.surfaceChip, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("补记分钟")
            .accessibilityIdentifier("dockCheckIn")
            Button { focus.open(FocusTarget(kind: .goal, id: goal.id)) } label: {
                HStack(spacing: 6) {
                    Image(systemName: "play.fill")
                    if running { FocusCountdown() } else { Text("开始专注") }
                }
                .font(.headline.weight(.black))
                .foregroundStyle(Color.onGoalAction)
                .frame(maxWidth: .infinity, minHeight: 54)
                .background(.actionFill, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .shadow(color: Color.black.opacity(0.25), radius: 10, y: 8)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(running ? "回到专注" : "开始专注")
            .accessibilityIdentifier("dockFocus")
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
    }
}

/// The goal's edit panel, styled like the task edit panel: name and (for counters) total,
/// written as they change; the type is read-only. Closing with a blank name or an invalid
/// total puts back the value the panel opened with (digits deleted on the way may have
/// written a shorter total meanwhile). Closes with "完成", a tap on the backdrop, a swipe down
/// on the header, Esc or the VoiceOver escape gesture.
private struct GoalEditPanel: View {
    enum Action { case complete, reopen, delete }

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorSchemeContrast) private var contrast
    let goal: TaskItem
    let onAction: (Action) -> Void

    @State private var name = ""
    @State private var target = ""
    @State private var unit = ""
    @State private var color: GoalColor = .mint
    @State private var icon: String?
    @State private var originalName = ""
    @State private var originalTarget: Int?
    @State private var isShown = false
    @AccessibilityFocusState private var titleFocused: Bool

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 26, style: .continuous)
        ZStack(alignment: .top) {
            backdrop
            VStack(alignment: .leading, spacing: 10) {
                header
                field("名称") {
                    TextField("目标名称", text: $name)
                        .accessibilityIdentifier("goalPanelName")
                }
                if goal.goalType == .counter {
                    HStack(spacing: 8) {
                        field("总数") {
                            TextField("正整数", text: $target)
                                .keyboardType(.numberPad)
                                .accessibilityIdentifier("goalPanelTarget")
                        }
                        // Focus goals always count minutes.
                        if !goal.isFocusGoal {
                            field("单位") {
                                TextField("可不填", text: $unit)
                                    .accessibilityIdentifier("goalPanelUnit")
                            }
                        }
                    }
                }
                Text("图标").font(.caption).foregroundStyle(Color.textSecondary)
                GoalIconPicker(selection: $icon, color: color)
                Text("类型：\(goal.goalType == .checklist ? "完成检查项" : goal.isFocusGoal ? "专注时长" : "累计数量")（创建后不能修改）")
                    .font(.caption)
                    .foregroundStyle(Color.textSecondary)
                VStack(spacing: 0) {
                    Divider()
                    if goal.status == .completed {
                        menuButton("恢复为进行中") { close(then: .reopen) }
                    } else {
                        menuButton("完成目标") { close(then: .complete) }
                    }
                    Divider()
                    menuButton("删除目标", role: .destructive) { close(then: .delete) }
                }
            }
            .padding(18)
            .padding(.top, 6)
            .background(Color.card, in: shape)
            .clipShape(shape)
            .overlay {
                if contrast == .increased { shape.strokeBorder(Color.textSecondary, lineWidth: 1) }
            }
            .shadow(color: .black.opacity(0.25), radius: 30, y: 24)
            .padding(.horizontal, 14)
            .padding(.top, 80)
            .scaleEffect(isShown || reduceMotion ? 1 : 0.94)
            .opacity(isShown ? 1 : 0)
            .accessibilityElement(children: .contain)
            .accessibilityAddTraits(.isModal)
            .accessibilityAction(.escape) { close() }
            .accessibilityIdentifier("editPanel")
        }
        .onChange(of: name) { _, new in _ = TaskStore.renameGoal(goal, to: new) }
        // Loading the shown color must not store it for goals that never had one.
        .onChange(of: color) { _, new in if new != goal.goalColor { goal.goalColorRaw = new.rawValue } }
        .onChange(of: icon) { _, new in goal.goalIcon = new }
        .onChange(of: unit) { _, new in
            if new.count > 4 { unit = String(new.prefix(4)) }
            goal.goalUnit = GoalRules.unit(from: new)
        }
        .onChange(of: target) { _, new in
            if let value = GoalRules.target(from: new) { goal.goalTarget = value }
        }
        .onAppear {
            name = goal.title
            originalName = goal.title
            originalTarget = goal.goalTarget
            target = "\(goal.goalTarget ?? 0)"
            unit = goal.goalUnit ?? ""
            color = goal.goalColor
            icon = goal.goalIcon
            withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .spring(response: 0.3, dampingFraction: 0.85)) { isShown = true }
            titleFocused = true
        }
    }

    private var header: some View {
        HStack {
            Text("编辑目标")
                .font(.title3.bold())
                .accessibilityAddTraits(.isHeader)
                .accessibilityFocused($titleFocused)
            Spacer()
            Button("完成") { close() }
                .font(.body.weight(.semibold))
                .frame(minWidth: 44, minHeight: 44)
                .keyboardShortcut(.cancelAction)
                .accessibilityIdentifier("panelDone")
        }
        .contentShape(Rectangle())
        .gesture(DragGesture(minimumDistance: 20).onEnded { value in
            if value.translation.height > 60 { close() }
        })
        .accessibilityAction(named: "收起") { close() }
    }

    private var backdrop: some View {
        ZStack {
            if reduceTransparency {
                Color.scrim.opacity(0.6)
            } else {
                Rectangle().fill(.ultraThinMaterial)
                Color.scrim.opacity(0.25)
            }
        }
        .ignoresSafeArea()
        .opacity(isShown ? 1 : 0)
        .contentShape(Rectangle())
        .onTapGesture { close() }
        .accessibilityHidden(true)
    }

    private func field(_ label: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.caption)
                .foregroundStyle(Color.textSecondary)
            content()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.surfaceNote, in: RoundedRectangle(cornerRadius: 12))
    }

    private func menuButton(_ title: String, role: ButtonRole? = nil, action: @escaping () -> Void) -> some View {
        Button(role: role, action: action) {
            Text(title)
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
        }
        .foregroundStyle(role == .destructive ? Color.priority(.high) : .primary)
    }

    /// Fades the panel out, then dismisses the cover without its slide and runs the action.
    private func close(then action: Action? = nil) {
        if GoalRules.name(from: name) == nil { goal.title = originalName }
        if goal.goalType == .counter, GoalRules.target(from: target) == nil { goal.goalTarget = originalTarget }
        withAnimation(.easeOut(duration: 0.2)) { isShown = false }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(200))
            var transaction = Transaction()
            transaction.disablesAnimations = true
            withTransaction(transaction) { dismiss() }
            if let action { onAction(action) }
        }
    }
}

/// Daily average and, with enough history, when the goal would be reached at that rate.
private struct PaceTiles: View {
    let pace: CheckInPace
    let unit: String?
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: 8))
            : AnyLayout(HStackLayout(spacing: 8))
        let projection = pace.projectedDate.map { "\(CalendarFormat.shortDate($0))达成" }
        layout {
            tile(caption: "日均", value: pace.averageText(unit: unit).replacingOccurrences(of: "日均 ", with: ""))
            if let projection {
                tile(caption: "按这个速度", value: projection)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([pace.averageText(unit: unit), projection.map { "按这个速度 \($0)" }].compactMap { $0 }.joined(separator: "，"))
        .accessibilityIdentifier("paceTile")
    }

    private func tile(caption: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(caption)
                .font(.caption)
                .foregroundStyle(Color.goalInkSecondary)
            Text(value)
                .font(.system(.headline, design: .rounded).weight(.heavy).monospacedDigit())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 10)
        .padding(.vertical, 9)
        .foregroundStyle(Color.goalInk)
        .background(Color.goalPage.opacity(0.5), in: RoundedRectangle(cornerRadius: 14))
    }
}

/// The last seven days as bars scaled to the busiest day; empty days are a thin line.
private struct WeekChart: View {
    let days: [DayTotal]
    let unit: String?
    let color: GoalColor
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let peak = max(days.map(\.total).max() ?? 0, 1)
        let sum = days.reduce(0) { $0 + $1.total }
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("最近 7 天").font(.subheadline.weight(.semibold))
                Spacer()
                Text("共 \(CheckInRules.quantity(sum, unit: unit))")
                    .font(.subheadline)
                    .foregroundStyle(Color.textSecondary)
            }
            HStack(alignment: .bottom, spacing: 8) {
                ForEach(days, id: \.day) { day in
                    let isToday = Calendar.current.isDateInToday(day.day)
                    VStack(spacing: 4) {
                        let bar = RoundedRectangle(cornerRadius: day.total > 0 ? 8 : 2)
                        bar
                            .fill(day.total == 0 ? Color.surfaceChip : (isToday ? Color.goalAction : Color.accentSoft))
                            .overlay {
                                if day.total > 0 && !isToday { bar.strokeBorder(Color.goalAction, lineWidth: 1.5) }
                            }
                            .frame(height: day.total > 0 ? max(64 * CGFloat(day.total) / CGFloat(peak), 4) : 4)
                        Text(label(day.day, isToday: isToday))
                            .font(.caption2)
                            .foregroundStyle(Color.textSecondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .frame(height: 84, alignment: .bottom)
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("最近 7 天")
        .accessibilityValue(spokenValue(sum: sum))
        .accessibilityIdentifier("weekChart")
    }

    /// "今天" for today, otherwise the weekday ("四"; the same short form at accessibility sizes).
    private func label(_ day: Date, isToday: Bool) -> String {
        if isToday && !dynamicTypeSize.isAccessibilitySize { return "今天" }
        return day.formatted(.dateTime.weekday(.narrow).locale(CalendarFormat.locale))
    }

    private func spokenValue(sum: Int) -> String {
        let parts = days.map { day in
            let name = Calendar.current.isDateInToday(day.day) ? "今天" : day.day.formatted(.dateTime.weekday(.wide).locale(CalendarFormat.locale))
            return "\(name) \(day.total)"
        }
        return (["共 \(CheckInRules.quantity(sum, unit: unit))"] + parts).joined(separator: "，")
    }
}

struct CheckInLogRow: View {
    let entry: CheckInLogEntry<GoalCheckIn>
    /// Movable rows sit in a button that opens the time sheet and carries the row's label
    /// and identifier; their time shows as a pill with a clock to hint at that.
    var isMovable = false

    var body: some View {
        let row = HStack(spacing: 12) {
            Text("+\(entry.amount)")
                .font(.body.weight(.semibold).monospacedDigit())
                .foregroundStyle(Color.accentColor)
                .frame(minWidth: 44, alignment: .leading)
            Text("\(entry.before) → \(entry.after)")
                .monospacedDigit()
            Spacer()
            if isMovable {
                HStack(spacing: 4) {
                    Image(systemName: "clock")
                        .font(.caption2)
                        .accessibilityHidden(true)
                    Text(time)
                }
                .font(.caption.monospacedDigit())
                .foregroundStyle(Color.textSecondary)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Color.surfaceChip, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            } else {
                Text(time)
                    .font(.caption)
                    .foregroundStyle(Color.textSecondary)
            }
        }
        if isMovable {
            row
        } else {
            row.accessibilityElement(children: .combine)
                .accessibilityIdentifier("checkInLogRow")
        }
    }

    private var time: String { entry.record.createdAt.formatted(.dateTime.hour().minute()) }

    /// "+1, 0 → 1, 21:10", the same as the combined label of a plain row.
    var spokenLabel: String { "+\(entry.amount), \(entry.before) → \(entry.after), \(time)" }
}

/// Moves a check-in to another day and time. Two rows, 日期 and 时间, each open their
/// system picker below them, one at a time. Day and time are separate state combined on
/// save, so neither picker clamps the other: a time past the goal's range stays as picked
/// and the sheet says why it cannot be saved (`CheckInRules.moveProblem`). The sheet fits
/// its rows (and the wheel); the calendar takes the full height. Works in whole minutes.
struct CheckInTimeSheet: View {
    enum Field { case date, time }

    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let goal: TaskItem
    let checkIn: GoalCheckIn
    /// Moves the check-in on the presenting page, which shows the undo toast.
    let onSave: (Date) -> Void

    /// Start of the chosen day.
    @State private var day: Date
    /// Only its hour and minute count.
    @State private var time: Date
    @State private var expanded: Field?
    @State private var detent: PresentationDetent
    // Measured parts of the fitted height: navigation bar, body, pinned footer.
    @State private var barHeight = Self.initialBar
    @State private var contentHeight = Self.initialContent
    @State private var footerHeight = Self.initialFooter
    private let original: Date
    private let completedAt: Date?
    /// The latest day the calendar offers: today, or the day a finished goal was completed.
    private let latestDay: Date

    private static let initialBar: CGFloat = 56
    private static let initialContent: CGFloat = 170
    private static let initialFooter: CGFloat = 100

    init(goal: TaskItem, checkIn: GoalCheckIn, onSave: @escaping (Date) -> Void) {
        self.goal = goal
        self.checkIn = checkIn
        self.onSave = onSave
        let minute = Calendar.current.dateInterval(of: .minute, for: checkIn.createdAt)?.start ?? checkIn.createdAt
        original = minute
        completedAt = goal.status == .completed ? goal.completedAt : nil
        latestDay = goal.checkInTimeRange(now: .now).upperBound
        _day = State(initialValue: Calendar.current.startOfDay(for: minute))
        _time = State(initialValue: minute)
        _detent = State(initialValue: .height(Self.initialBar + Self.initialContent + Self.initialFooter))
    }

    var body: some View {
        let chosen = CheckInRules.moveDate(day: day, time: time)
        let problem = CheckInRules.moveProblem(chosen, completedAt: completedAt, now: .now)
        NavigationStack {
            Group {
                // Pickers outside a scroll view, so the wheel, the sheet and swipe-to-close
                // do not fight over one vertical drag; only huge text may need to scroll.
                if dynamicTypeSize.isAccessibilitySize {
                    ScrollView { content }
                } else {
                    content.frame(maxHeight: .infinity, alignment: .top)
                }
            }
            .background {
                // Reads the navigation bar's height, which the fitted detent must include.
                Color.clear
                    .onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.top } action: { height in
                        barHeight = max(height, 44)
                        fit()
                    }
                    .ignoresSafeArea()
            }
            .safeAreaInset(edge: .bottom) { footer(chosen: chosen, problem: problem) }
            .navigationTitle("改打卡时间")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                        .keyboardShortcut(.cancelAction)
                }
            }
        }
        // The detent follows `expanded`. With the calendar open the fitted height stays on
        // offer, so dragging down to it closes the calendar instead of the sheet.
        .presentationDetents(expanded == .date ? [.height(sheetHeight), .large] : [.height(sheetHeight)], selection: $detent)
        .onChange(of: detent) { _, new in
            if new != .large, expanded == .date { withAnimation { expanded = nil } }
        }
        .accessibilityIdentifier("checkInTimeSheet")
    }

    private var content: some View {
        VStack(spacing: 16) {
            Text("+\(CheckInRules.quantity(checkIn.amount, unit: goal.goalUnit)) · 原来 \(CalendarFormat.dayLabel(checkIn.createdAt)) \(CalendarFormat.time(checkIn.createdAt))")
                .font(.subheadline)
                .foregroundStyle(Color.textSecondary)
                .multilineTextAlignment(.center)
            VStack(spacing: 0) {
                fieldRow(.date, title: "日期", value: dayText(day), identifier: "checkInDateRow")
                if expanded == .date {
                    DatePicker("日期", selection: $day, in: ...latestDay, displayedComponents: .date)
                        .datePickerStyle(.graphical)
                        .tint(Color.brand)
                        .padding(.horizontal, 8)
                        .background(Color.card)
                        .accessibilityIdentifier("checkInTimePicker")
                }
                Rectangle()
                    .fill(Color.surfaceChip)
                    .frame(height: 1)
                fieldRow(.time, title: "时间", value: CalendarFormat.time(time), identifier: "checkInTimeRow")
                if expanded == .time {
                    // No range: a later time is flagged, never clamped (see the type's doc).
                    DatePicker("时间", selection: $time, displayedComponents: .hourAndMinute)
                        .datePickerStyle(.wheel)
                        .labelsHidden()
                        .frame(maxWidth: .infinity)
                        .background(Color.card)
                        .accessibilityIdentifier("checkInClockPicker")
                }
            }
            .background(Color.goalPage)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .padding(.horizontal, 20)
        .padding(.top, 4)
        .padding(.bottom, 8)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height in
            // The calendar's height is not the fitted one; keep the last fitted value.
            guard expanded != .date else { return }
            contentHeight = height
            fit()
        }
    }

    private func footer(chosen: Date, problem: String?) -> some View {
        VStack(spacing: 6) {
            // Two lines kept for the warning, so the sheet does not jump while the wheel turns.
            Text(problem ?? " ")
                .font(.footnote)
                .lineLimit(2, reservesSpace: true)
                .foregroundStyle(Color.destructiveText)
                .multilineTextAlignment(.center)
                .opacity(problem == nil ? 0 : 1)
                .accessibilityHidden(problem == nil)
                .accessibilityIdentifier("checkInTimeProblem")
            Button { save(chosen) } label: {
                Text(CheckInRules.moveButtonTitle(chosen, now: .now))
                    .font(.headline.weight(.black))
                    .foregroundStyle(Color.onGoalAction)
                    .frame(maxWidth: .infinity, minHeight: 52)
                    .background(Color.goalAction.opacity(problem == nil ? 1 : 0.4), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .buttonStyle(.plain)
            .disabled(problem != nil)
            .keyboardShortcut(.defaultAction)
            .accessibilityHint(problem ?? "")
            .accessibilityIdentifier("saveCheckInTime")
        }
        .padding(.horizontal, 20)
        .padding(.top, 4)
        .padding(.bottom, 12)
        .background(Color.card)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height in
            footerHeight = height
            fit()
        }
    }

    private func fieldRow(_ field: Field, title: String, value: String, identifier: String) -> some View {
        let isOpen = expanded == field
        return Button { toggle(field) } label: {
            HStack {
                Text(title)
                Spacer(minLength: 8)
                Text(value)
                    .fontWeight(.medium)
                    .monospacedDigit()
                    .foregroundStyle(isOpen ? Color.brand : Color.primary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(isOpen ? Color.accentSoft : Color.card, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
            .padding(.horizontal, 14)
            .frame(minHeight: 52)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityValue("\(value)，\(isOpen ? "已展开" : "已收起")")
        .accessibilityIdentifier(identifier)
    }

    /// "今天", "昨天", "前天", else "11月25日 周三".
    private func dayText(_ day: Date) -> String {
        CheckInRules.dayWord(day, now: .now) ?? CalendarFormat.dayLabel(day)
    }

    private var sheetHeight: CGFloat {
        min(barHeight + contentHeight + footerHeight, (UIScreen.main.bounds.height * 0.9).rounded())
    }

    /// Opens one picker at a time; tapping the open row closes it.
    private func toggle(_ field: Field) {
        withAnimation(.snappy) { expanded = expanded == field ? nil : field }
        detent = expanded == .date ? .large : .height(sheetHeight)
    }

    /// Keeps the sheet at its fitted height, except while the calendar holds it at full.
    private func fit() {
        guard expanded != .date else { return }
        detent = .height(sheetHeight)
    }

    /// Saving the minute it already had changes nothing.
    private func save(_ chosen: Date) {
        guard CheckInRules.moveProblem(chosen, completedAt: completedAt, now: .now) == nil else { return }
        if chosen != original { onSave(chosen) }
        dismiss()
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
                        .font(.system(size: 52, weight: .black, design: .rounded).monospacedDigit())
                        .frame(width: 120)
                        .onSubmit(confirm)
                        .accessibilityLabel(goal.goalUnit.map { "数量，单位\($0)" } ?? "数量")
                        .accessibilityIdentifier("checkInAmountField")
                        .overlay(alignment: .trailing) {
                            if let unit = goal.goalUnit {
                                Text(unit)
                                    .font(.callout)
                                    .foregroundStyle(Color.textSecondary)
                                    .offset(x: 6)
                                    .accessibilityHidden(true)
                            }
                        }
                    stepButton("plus", label: "增加") { step(1) }
                }
                HStack(spacing: 8) {
                    ForEach(CheckInRules.quickAmounts, id: \.self) { value in
                        Chip(title: "\(value)", isSelected: amount == value, selectedBorder: Color.goalInk) { input = "\(value)" }
                            .accessibilityIdentifier("amountChip.\(value)")
                    }
                }
                Text(amount.map { CheckInRules.preview(done: done, amount: $0, target: goal.goalTarget ?? 0, unit: goal.goalUnit) } ?? "请输入正整数")
                    .font(.footnote)
                    .foregroundStyle(Color.textSecondary)
                Button(action: confirm) {
                    Text(amount.map { CheckInRules.buttonTitle(amount: $0, unit: goal.goalUnit) } ?? "打卡")
                        .font(.headline)
                        .font(.headline.weight(.black))
                        .foregroundStyle(Color.onGoalAction)
                        .frame(maxWidth: .infinity, minHeight: 52)
                        .background(Color.goalAction.opacity(amount == nil ? 0.4 : 1), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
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
                .foregroundStyle(Color.goalInk)
                .frame(width: 46, height: 46)
                .background(Circle().fill(Color.accentSoft))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}
