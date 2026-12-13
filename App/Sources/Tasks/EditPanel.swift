import QingCore
import SwiftData
import SwiftUI

/// Which task the edit panel shows, and for which page. Lives at the root so the panel
/// covers the navigation bar and the tab bar (task-page EXPERIENCE.md, "编辑面板").
@MainActor
@Observable
final class EditPanelPresenter {
    private(set) var task: TaskItem?
    /// True while the panel shrinks back into its card; the page stays frozen until then.
    private(set) var isClosing = false
    /// Where the tapped card sits on screen; the panel grows out of it and shrinks back.
    @ObservationIgnored var sourceFrame: CGRect?
    @ObservationIgnored private(set) var page: TaskPage = .taskCenter
    @ObservationIgnored private(set) var feedback: CompletionFeedback?
    /// The task as it was when the panel opened.
    @ObservationIgnored private(set) var opened: Snapshot?
    /// Set by pages that pick their own hint on close (the Calendar tab).
    @ObservationIgnored private var onClose: ((TaskItem, Snapshot) -> Void)?

    struct Snapshot {
        let status: TaskStatus
        let dueDate: Date?
        let completedAt: Date?
    }

    var isOpen: Bool { task != nil && !isClosing }

    func open(
        _ task: TaskItem, from page: TaskPage, feedback: CompletionFeedback,
        onClose: ((TaskItem, Snapshot) -> Void)? = nil
    ) {
        self.page = page
        self.feedback = feedback
        self.onClose = onClose
        opened = Snapshot(status: task.status, dueDate: task.dueDate, completedAt: task.completedAt)
        isClosing = false
        self.task = task
    }

    /// After the panel closes: a completed task whose completion day left the day the page
    /// shows gets a hint; undo puts the completion time back.
    static func showCompletionHint(for task: TaskItem, opened: Snapshot, shownDay: Date?, feedback: CompletionFeedback?) {
        guard task.status == .completed, opened.status == .completed,
              let old = opened.completedAt, let new = task.completedAt,
              let hint = CompletionTime.leaveHint(from: old, to: new, shownDay: shownDay, now: .now)
        else { return }
        feedback?.show(hint) { TaskStore.moveCompletion(task, to: old) }
    }

    /// Closes the panel. A task whose new due date moved it off the page gets a leave hint.
    /// Without `showingHint` (give up, delete) the card is gone, so the panel only fades.
    func close(showingHint: Bool = true, reduceMotion: Bool = false) {
        guard let task, !isClosing else { return }
        if showingHint, task.deletedAt == nil, let opened {
            if let onClose {
                onClose(task, opened)
            } else if task.status == .open,
                      let hint = LeaveHint.afterEdit(page: page, from: opened.dueDate, to: task.dueDate, now: .now) {
                feedback?.showHint(hint)
            } else {
                // Task Center shows today's completed tasks; the Inbox's are not split by day.
                Self.showCompletionHint(for: task, opened: opened, shownDay: page == .taskCenter ? .now : nil, feedback: feedback)
            }
        }
        guard showingHint, !reduceMotion, sourceFrame != nil else {
            withAnimation(.easeOut(duration: 0.25)) { self.task = nil }
            return
        }
        // Shrink back into the card (EditPanelScreen animates on isClosing), then remove.
        withAnimation(.spring(response: 0.3, dampingFraction: 0.9)) { isClosing = true }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(300))
            guard self.task?.id == task.id else { return }
            self.task = nil
            isClosing = false
        }
    }
}

/// Backdrop and panel shown over the whole app while a task is edited.
struct EditPanelOverlay: View {
    @Environment(EditPanelPresenter.self) private var presenter
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            if let task = presenter.task, let feedback = presenter.feedback {
                EditPanelScreen(
                    task: task,
                    feedback: feedback,
                    sourceFrame: presenter.sourceFrame,
                    isClosing: presenter.isClosing,
                    openedCompletedAt: presenter.opened?.completedAt
                ) { presenter.close(showingHint: $0, reduceMotion: reduceMotion) }
                    .id(task.id)
                    .transition(.opacity)
            }
        }
        // While the panel fades out, taps go to the page below, not to its chips.
        .allowsHitTesting(presenter.isOpen)
    }
}

private struct EditPanelScreen: View {
    @Bindable var task: TaskItem
    let feedback: CompletionFeedback
    let sourceFrame: CGRect?
    let isClosing: Bool
    let openedCompletedAt: Date?
    let onClose: (_ showingHint: Bool) -> Void

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// False at the card, true at the center. Animated on appear and on close.
    @State private var isLifted = false
    @State private var panelFrame: CGRect = .zero

    private var lifted: Bool { isLifted && !isClosing }

    var body: some View {
        ZStack {
            backdrop
                .opacity(lifted || reduceMotion || sourceFrame == nil ? 1 : 0)
            VStack(spacing: 0) {
                EditPanel(task: task, feedback: feedback, openedCompletedAt: openedCompletedAt, onClose: onClose)
                    .frame(maxHeight: 600)
                    .background(GeometryReader { proxy in
                        Color.clear
                            .onAppear { panelFrame = proxy.frame(in: .global) }
                            // The global frame includes the zoom's own scale and offset. Taking it
                            // while zoomed feeds the transform back into itself and the layout never
                            // settles (closing with the keyboard up hung the main thread), so only
                            // the untransformed frame counts.
                            .onChange(of: proxy.frame(in: .global)) { _, new in
                                if lifted || zoomSource == nil { panelFrame = new }
                            }
                    })
                    .modifier(ZoomFromCard(source: zoomSource, target: panelFrame, isAtTarget: lifted))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                ToastSlot(feedback: feedback)
            }
        }
        .task {
            // Wait one layout pass so the panel's frame is known and it can start on the card.
            try? await Task.sleep(for: .milliseconds(20))
            withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) { isLifted = true }
        }
    }

    /// The card's frame, or nil to skip the zoom (Reduce Motion, unknown position).
    private var zoomSource: CGRect? {
        guard !reduceMotion, let sourceFrame, sourceFrame.width > 0 else { return nil }
        return sourceFrame
    }

    /// Blur plus a dim layer; opaque without blur under Reduce Transparency.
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
        .contentShape(Rectangle())
        .onTapGesture { onClose(true) }
        .accessibilityHidden(true)
    }
}

/// The floating editor: title, note, due date, priority and subtasks. Every change is
/// written to the model at once; closing commits the title (a blank title reverts).
private struct EditPanel: View {
    @Bindable var task: TaskItem
    let feedback: CompletionFeedback
    /// When the task was done, if it was done when the panel opened. Checking it again
    /// after unchecking keeps that time, so the calendar entry stays on its day.
    let openedCompletedAt: Date?
    let onClose: (_ showingHint: Bool) -> Void

    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(FocusController.self) private var focusSession
    @State private var title = ""
    @State private var isPickingDate = false
    /// Which completion-time picker is open below its chips; at most one picker in the
    /// panel is open, this or the due-date calendar.
    @State private var completionPicker: CompletionPicker?
    /// The wheel's own value, apart from the task, so a time later than now stays as
    /// picked (and says why) instead of being clamped (slice 56's lesson).
    @State private var wheelTime = Date.now
    /// True once the open wheel has written a time, so closing it speaks the result.
    @State private var wheelMovedCompletion = false
    /// The completion time last written in this panel; checking the task again after
    /// un-checking it uses this one.
    @State private var lastCompletedAt: Date?
    @FocusState private var focus: UUID?
    @FocusState private var titleFocused: Bool
    @AccessibilityFocusState private var titleA11yFocused: Bool

    private var isOpenTask: Bool { task.status == .open }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 28, style: .continuous)
        VStack(spacing: 0) {
            List {
                header
                if let due = task.dueDate, isOpenTask, due < Calendar.current.startOfDay(for: .now) {
                    OverdueBadge(text: "逾期 · 原定 \(due.formatted(.dateTime.month().day()))", hidden: false)
                        .panelRow()
                }
                TextField("添加备注", text: $task.note, axis: .vertical)
                    .lineLimit(1...10)
                    .font(.subheadline)
                    .padding(10)
                    .background(Color.surfaceChip, in: RoundedRectangle(cornerRadius: 12))
                    .accessibilityIdentifier("panelNote")
                    .panelRow()
                if isOpenTask && !task.isGenerated { focusSection }
                if CompletionTime.canEdit(task) {
                    completionSection
                } else if let completedAt = task.completedAt, !isOpenTask {
                    Text("完成于 \(CalendarFormat.dayLabel(completedAt)) \(CalendarFormat.time(completedAt))")
                        .font(.subheadline)
                        .foregroundStyle(Color.goalInkSecondary)
                        .accessibilityLabel("完成于 \(completedAt.formatted(.dateTime.month().day().weekday(.wide).hour().minute().locale(CalendarFormat.locale)))")
                        .accessibilityIdentifier("panelCompletedAt")
                        .panelRow(top: 10)
                }
                dateSection
                prioritySection
                subtaskSection
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .followsSubtaskAdds()
            .scrollDismissesKeyboard(.interactively)
            .environment(\.defaultMinListRowHeight, 0)
        }
        .background(Color.card)
        .clipShape(shape)
        .overlay {
            if contrast == .increased { shape.strokeBorder(Color.goalInkSecondary, lineWidth: 1) }
        }
        .shadow(color: .black.opacity(0.25), radius: 30, y: 24)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape) { close() }
        .accessibilityIdentifier("editPanel")
        .onAppear {
            title = task.title
            titleA11yFocused = true
        }
    }

    // MARK: Header

    private var header: some View {
        HStack(spacing: 12) {
            TaskCheckbox(task: task) {
                if task.status == .completed {
                    // The completion section goes away; it comes back closed if re-checked.
                    completionPicker = nil
                    feedback.reopen(task)
                } else {
                    feedback.complete(task, at: lastCompletedAt ?? openedCompletedAt ?? .now)
                }
            }
            TextField("任务标题", text: $title, axis: .vertical)
                .font(.title3.bold())
                .focused($titleFocused)
                .accessibilityFocused($titleA11yFocused)
                .onSubmit(commitTitle)
                // Written as you type, so every way of closing keeps it; blank is not saved.
                .onChange(of: title) { _, new in
                    if let normalized = QuickAdd.title(from: new) { task.title = normalized }
                }
                .accessibilityIdentifier("panelTitle")
            Menu {
                if isOpenTask {
                    Button("放弃", systemImage: "xmark.circle") {
                        commitTitle()
                        onClose(false)
                        feedback.markWontDo(task)
                    }
                }
                Button("删除", systemImage: "trash", role: .destructive) {
                    commitTitle()
                    onClose(false)
                    feedback.trash(task)
                }
            } label: {
                Image(systemName: "ellipsis.circle")
                    .foregroundStyle(Color.textSecondary)
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel("更多操作")
            .accessibilityIdentifier("panelMore")
            Button(action: close) {
                Text("完成")
                    .font(.subheadline.weight(.heavy))
                    .foregroundStyle(Color.onGoalAction)
                    .padding(.horizontal, 12)
                    .frame(minHeight: 32)
                    .background(.actionFill, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .keyboardShortcut(.cancelAction)
            .accessibilityIdentifier("panelDone")
        }
        .panelRow(top: 10)
        // Pulling the header down closes the panel, like tapping the backdrop.
        .gesture(
            DragGesture(minimumDistance: 20).onEnded { value in
                if value.translation.height > 80 { close() }
            }
        )
        .accessibilityAction(named: "收起") { close() }
    }

    // MARK: Due date and priority

    private var dateSection: some View {
        let now = Date.now
        let custom = task.dueDate != nil && QuickDate.highlighted(for: task.dueDate, now: now) == nil
        return Group {
            sectionLabel("截止日期")
            FlowLayout(spacing: 8) {
                ForEach([QuickDate.today, .tomorrow, .nextMonday], id: \.self) { preset in
                    let selected = QuickDate.highlighted(for: task.dueDate, now: now) == preset
                    Chip(title: preset.title, isSelected: selected) {
                        withAnimation { task.dueDate = preset.toggled(current: task.dueDate, now: now) }
                    }
                    .accessibilityHint(selected ? "再次轻点清除日期" : "")
                    .accessibilityIdentifier("panelDate.\(preset.identifier)")
                }
                Chip(
                    title: custom ? task.dueDate!.formatted(.dateTime.month().day()) : "选日期",
                    systemImage: "calendar",
                    isSelected: custom || isPickingDate
                ) {
                    // The calendar needs the room the keyboard takes.
                    titleFocused = false
                    focus = nil
                    withAnimation {
                        isPickingDate.toggle()
                        completionPicker = nil
                    }
                }
                .accessibilityLabel("选择日期")
                .accessibilityHint("展开日历")
                .accessibilityIdentifier("panelDate.pick")
            }
            .panelRow()
            if isPickingDate {
                DatePicker(
                    "截止日期",
                    selection: Binding(get: { task.dueDate ?? now }, set: { task.dueDate = Calendar.current.startOfDay(for: $0) }),
                    displayedComponents: .date
                )
                .datePickerStyle(.graphical)
                // accent-text, not accent: the picker writes text in its tint (calendar DESIGN.md).
                .tint(Color.brand)
                .labelsHidden()
                .panelRow()
            }
        }
    }

    // MARK: Completion time (spec-completion-time)

    enum CompletionPicker { case calendar, clock }

    /// 完成时间: day chips and a time chip that write as soon as they are tapped.
    private var completionSection: some View {
        let now = Date.now
        let completedAt = task.completedAt ?? now
        let selected = CompletionTime.highlighted(for: completedAt, now: now)
        let time = CalendarFormat.time(completedAt)
        return Group {
            sectionLabel("完成时间")
            FlowLayout(spacing: 8) {
                ForEach(CompletionTime.DayChip.allCases, id: \.self) { chip in
                    Chip(title: chip.title, isSelected: selected == chip, soft: true) {
                        // The selected chip does nothing: a completion time cannot be cleared.
                        guard selected != chip else { return }
                        moveCompletion(to: CompletionTime.moving(completedAt, toDay: chip.day(relativeTo: .now), now: .now))
                    }
                    .accessibilityLabel("完成日 \(chip.title)")
                    .accessibilityIdentifier("panelCompleted.\(chip.identifier)")
                }
                Chip(
                    title: selected == nil ? completedAt.formatted(.dateTime.month().day()) : "选日期",
                    systemImage: "calendar",
                    isSelected: selected == nil || completionPicker == .calendar,
                    soft: true
                ) { toggleCompletionPicker(.calendar) }
                    .accessibilityLabel("选择完成日期")
                    .accessibilityHint("展开日历")
                    .accessibilityIdentifier("panelCompleted.pick")
                Chip(title: time, systemImage: "clock", isSelected: completionPicker == .clock, soft: true) {
                    toggleCompletionPicker(.clock)
                }
                .accessibilityLabel("完成时刻 \(time)")
                .accessibilityHint(completionPicker == .clock ? "收起时刻选择" : "展开时刻选择")
                .accessibilityIdentifier("panelCompletedTime")
            }
            .panelRow()
            if completionPicker == .calendar {
                DatePicker(
                    "完成日期",
                    selection: Binding(get: { completedAt }, set: { day in
                        moveCompletion(to: CompletionTime.moving(completedAt, toDay: day, now: .now))
                        withAnimation { completionPicker = nil }
                    }),
                    in: ...now,
                    displayedComponents: .date
                )
                .datePickerStyle(.graphical)
                .tint(Color.brand)
                .labelsHidden()
                .accessibilityIdentifier("panelCompletedCalendar")
                .panelRow()
            }
            if completionPicker == .clock {
                completionClock(on: completedAt)
            }
        }
    }

    /// The inline time wheel. It writes each time it settles; a time later than now is not
    /// written and the problem shows below it.
    private func completionClock(on completedAt: Date) -> some View {
        let problem = TimeMove.problem(TimeMove.moveDate(day: completedAt, time: wheelTime), now: .now)
        return VStack(spacing: 4) {
            DatePicker("完成时刻", selection: $wheelTime, displayedComponents: .hourAndMinute)
                .datePickerStyle(.wheel)
                .labelsHidden()
                .accessibilityIdentifier("panelCompletedClock")
            if let problem {
                Text(problem)
                    .font(.footnote)
                    .foregroundStyle(Color.destructiveText)
            }
        }
        .frame(maxWidth: .infinity)
        .onChange(of: wheelTime) { _, wheel in
            guard let current = task.completedAt,
                  let date = CompletionTime.setting(time: wheel, on: current, now: .now) else { return }
            moveCompletion(to: date, announce: false)
        }
        .panelRow()
    }

    private func toggleCompletionPicker(_ picker: CompletionPicker) {
        titleFocused = false
        focus = nil
        if picker == .clock { wheelTime = task.completedAt ?? .now }
        // The wheel's result is spoken once, when it closes, not on every turn. Closing the
        // whole panel instead leaves it to the leave hint; VoiceOver already read the wheel.
        if completionPicker == .clock, wheelMovedCompletion, let date = task.completedAt { announceCompletion(date) }
        wheelMovedCompletion = false
        withAnimation {
            completionPicker = completionPicker == picker ? nil : picker
            isPickingDate = false
        }
    }

    /// Writes a new completion time. Chips and the calendar speak it at once; the wheel
    /// (`announce: false`) waits until it closes.
    private func moveCompletion(to date: Date, announce: Bool = true) {
        guard withAnimation(.default, { TaskStore.moveCompletion(task, to: date) }) != nil else { return }
        lastCompletedAt = date
        if announce {
            announceCompletion(date)
            // Keep an open wheel on the new time, so it never shows a value it did not write.
            wheelTime = date
        } else {
            wheelMovedCompletion = true
        }
    }

    private func announceCompletion(_ date: Date) {
        AccessibilityNotification.Announcement("完成时间已改到 \(CalendarFormat.dayLabel(date)) \(CalendarFormat.time(date))").post()
    }

    private var prioritySection: some View {
        Group {
            sectionLabel("优先级")
            FlowLayout(spacing: 8) {
                ForEach([TaskPriority.high, .medium, .low, .none], id: \.self) { value in
                    Chip(title: value.title, dot: Color.priority(value), isSelected: task.priority == value) {
                        withAnimation { task.priority = value }
                    }
                    .accessibilityLabel("\(value.title)优先级")
                    .accessibilityIdentifier("panelPriority.\(value.identifier)")
                }
            }
            .panelRow()
        }
    }

    // MARK: Subtasks (spec-subtasks rules, moved here from task detail)

    @ViewBuilder
    private var subtaskSection: some View {
        let subtasks = SubtaskRules.visible(task.subtasks ?? [])
        let editable = SubtaskRules.isEditable(parent: task)
        if editable || !subtasks.isEmpty {
            let progress = SubtaskRules.progress(subtasks)
            sectionLabel(progress.isShown ? "子任务 \(progress.text)" : "子任务")
            ForEach(subtasks) { subtask in
                HStack(spacing: 12) {
                    SubtaskCheckbox(subtask: subtask, isEnabled: editable)
                    SubtaskTitleField(subtask: subtask)
                        .font(.subheadline)
                        .disabled(!editable)
                }
                .padding(.leading, 4)
                .panelRow(top: 2, bottom: 2)
                .deleteDisabled(!editable)
                .moveDisabled(!editable)
            }
            .onDelete { offsets in
                for index in offsets { feedback.delete(subtasks[index]) }
            }
            .onMove { SubtaskRules.move(subtasks, from: $0, to: $1) }
            if editable {
                SubtaskAddField(task: task, identifier: "subtaskAddField", focus: $focus)
                    .padding(.leading, 6)
                    .panelRow(top: 2, bottom: 2)
            }
        }
    }

    // MARK: Focus

    /// Focus so far and "开始专注", which closes the panel and opens the focus page.
    private var focusSection: some View {
        let total = focusSession.totals[task.id]
        return Group {
            sectionLabel("专注")
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(total.map { "已专注 \($0.count) 个番茄" } ?? "还没有专注过")
                        .font(.subheadline)
                    Text(total.map { "共 \(FocusStats.format(seconds: $0.totalSeconds))" } ?? "一个番茄 \(focusSession.config.focusMinutes) 分钟")
                        .font(.caption)
                        .foregroundStyle(Color.textSecondary)
                }
                .accessibilityElement(children: .combine)
                Spacer(minLength: 0)
                Button {
                    commitTitle()
                    onClose(false)
                    focusSession.open(FocusTarget(kind: .task, id: task.id))
                } label: {
                    Label(focusSession.isFocusing(on: task.id) ? "回到专注" : "开始专注", systemImage: "play.fill")
                        .font(.subheadline.weight(.heavy))
                        .foregroundStyle(Color.onGoalAction)
                        .padding(.horizontal, 14)
                        .frame(minHeight: 40)
                        .background(.actionFill, in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("panelFocus")
            }
            .padding(10)
            .background(Color.surfaceChip, in: RoundedRectangle(cornerRadius: 16))
            .panelRow()
        }
    }

    private func sectionLabel(_ text: String) -> some View {
        Text(text)
            .font(.caption)
            .foregroundStyle(Color.textSecondary)
            .accessibilityAddTraits(.isHeader)
            .panelRow(top: 10, bottom: 0)
    }

    // MARK: Actions

    private func commitTitle() {
        if let normalized = QuickAdd.title(from: title) {
            task.title = normalized
        }
        title = task.title
    }

    private func close() {
        commitTitle()
        onClose(true)
    }
}

/// Scales and moves the panel so it sits on the card at `isAtTarget == false`.
private struct ZoomFromCard: ViewModifier {
    let source: CGRect?
    let target: CGRect
    let isAtTarget: Bool

    func body(content: Content) -> some View {
        // One transform whose values change, so SwiftUI interpolates instead of crossfading.
        let zoom = source != nil && target.width > 0 && !isAtTarget
        // The card is much shorter than the panel, so height scales on its own.
        let scale = zoom
            ? CGSize(width: source!.width / target.width, height: source!.height / target.height)
            : CGSize(width: 1, height: 1)
        let offset = zoom ? CGSize(width: source!.midX - target.midX, height: source!.midY - target.midY) : .zero
        content
            .scaleEffect(scale, anchor: .center)
            .offset(offset)
            .opacity(zoom ? 0.4 : 1)
    }
}

private extension View {
    /// A borderless row inside the panel's list.
    func panelRow(top: CGFloat = 4, bottom: CGFloat = 4) -> some View {
        listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
            .listRowInsets(EdgeInsets(top: top, leading: 16, bottom: bottom, trailing: 12))
    }
}

extension Color {
    /// Dim layer behind the edit panel.
    static let scrim = Color(light: 0x1E281C, dark: 0x000000)
}
