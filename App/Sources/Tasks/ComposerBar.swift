import QingCore
import SwiftUI

/// The bottom composer of the task center and the Inbox (task-page EXPERIENCE.md, Component
/// Patterns "底部输入条"). Collapsed it is one line; expanded it adds tasks in a row with a
/// due date and priority picked from chips.
struct ComposerBar: View {
    let page: TaskPage
    let now: Date
    /// Called with the raw text; the caller normalizes and adds the task.
    /// The caller covers its list while this is true (`dismissesComposer`) and sets it to
    /// false to close the bar.
    @Binding var isExpanded: Bool
    let onSubmit: (_ text: String, _ due: Date?, _ priority: TaskPriority) -> Void

    @State private var text = ""
    @State private var due: Date?
    @State private var priority: TaskPriority = .none
    @State private var isPickingDate = false
    @FocusState private var focused: Bool

    private var placeholder: String { page == .taskCenter ? "准备做什么？" : "记下来，稍后整理" }
    private var canSubmit: Bool { QuickAdd.title(from: text) != nil }

    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        Group {
            if isExpanded { expanded } else { collapsed }
        }
        .paperCard(cornerRadius: 18)
        .dragDownDismisses(collapse)
        .padding(.horizontal, 12)
        .padding(.bottom, 8)
        .onChange(of: isExpanded) { _, expanded in
            if !expanded { isPickingDate = false; focused = false }
        }
        .onChange(of: focused) { _, isFocused in
            guard !isFocused else { return }
            // Dismissing the keyboard collapses the bar; unsent text is kept. Opening the date
            // picker drops focus for a moment, so check again later.
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(300))
                if !focused && !isPickingDate && isExpanded { collapse() }
            }
        }
    }

    private var collapsed: some View {
        Button(action: expand) {
            // ponytail: still a button that expands on tap; it only looks like the Ideas field.
            HStack(spacing: 8) {
                Text(text.isEmpty ? placeholder : text)
                    .foregroundStyle(text.isEmpty ? Color.textSecondary : .primary)
                    .lineLimit(1)
                Spacer(minLength: 0)
                // Faded: a tap here only opens the bar.
                sendMark.opacity(0.25)
            }
            .padding(.leading, 15)
            .padding(.trailing, 4)
            .frame(minHeight: 50)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("新建任务")
        .accessibilityHint(placeholder)
        .accessibilityIdentifier("composer")
    }

    private var expanded: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                // Vertical axis: Return types a newline instead of ending editing, so the
                // keyboard stays up for the next task and keys typed right after are not lost.
                TextField(placeholder, text: $text, axis: .vertical)
                    .lineLimit(1...3)
                    .focused($focused)
                    .submitLabel(.done)
                    .onChange(of: text) { _, new in
                        guard new.contains("\n") else { return }
                        text = new.replacingOccurrences(of: "\n", with: "")
                        submit()
                    }
                    .onKeyPress(.escape) { collapse(); return .handled }
                    .accessibilityIdentifier("composerField")
                Button(action: submit) {
                    sendMark.opacity(canSubmit ? 1 : 0.25)
                }
                .buttonStyle(.plain)
                .disabled(!canSubmit)
                .accessibilityLabel("添加")
                .keyboardShortcut(.defaultAction)
                .accessibilityIdentifier("composerSubmit")
            }
            FlowLayout(spacing: 6) {
                ForEach([QuickDate.today, .tomorrow, .nextMonday], id: \.self) { dateChip($0) }
                pickDateChip
            }
            FlowLayout(spacing: 6) {
                ForEach([TaskPriority.high, .medium, .low, .none], id: \.self) { priorityChip($0) }
            }
            if isPickingDate {
                DatePicker("截止日期", selection: Binding(get: { due ?? now }, set: { due = Calendar.current.startOfDay(for: $0) }),
                           displayedComponents: .date)
                    .datePickerStyle(.graphical)
                    .tint(Color.brand)
                    .labelsHidden()
            }
        }
        .padding(.leading, 15)
        .padding(.trailing, 4)
        .padding(.vertical, 6)
        .accessibilityAction(.escape, collapse)
    }

    /// 36pt send circle in a 44pt hit area, same as the Ideas composer.
    private var sendMark: some View {
        Image(systemName: "arrow.up")
            .font(.body.weight(.bold))
            .foregroundStyle(Color.onGoalAction)
            .frame(width: 36, height: 36)
            .background(Circle().fill(.actionFill))
            .frame(width: 44, height: 44)
            .contentShape(Rectangle())
    }

    // MARK: Chips

    private func dateChip(_ preset: QuickDate) -> some View {
        let selected = QuickDate.highlighted(for: due, now: now) == preset
        return Chip(title: preset.title, isSelected: selected) {
            due = preset.toggled(current: due, now: now)
        }
        .accessibilityHint(selected ? "再次轻点清除日期" : "")
        .accessibilityIdentifier("composerDate.\(preset.identifier)")
    }

    private var pickDateChip: some View {
        let custom = due != nil && QuickDate.highlighted(for: due, now: now) == nil
        let title = custom ? due!.formatted(.dateTime.month().day()) : "选日期"
        return Chip(title: title, systemImage: "calendar", isSelected: custom || isPickingDate) {
            isPickingDate.toggle()
            // The calendar needs the room the keyboard takes.
            focused = !isPickingDate
        }
        .accessibilityLabel(custom ? "截止日期 \(title)" : "选择日期")
        .accessibilityHint("展开日历")
        .accessibilityIdentifier("composerDate.pick")
    }

    private func priorityChip(_ value: TaskPriority) -> some View {
        Chip(
            title: value.title,
            dot: Color.priority(value),
            isSelected: priority == value
        ) { priority = value }
        .accessibilityLabel("\(value.title)优先级")
        .accessibilityIdentifier("composerPriority.\(value.identifier)")
    }

    // MARK: Actions

    private func expand() {
        if text.isEmpty {
            due = ComposerRules.defaultDue(on: page, now: now)
            priority = .none
        }
        withAnimation(.easeOut(duration: 0.2)) { isExpanded = true }
        focused = true
    }

    private func collapse() {
        isPickingDate = false
        focused = false
        withAnimation(.easeOut(duration: 0.2)) { isExpanded = false }
    }

    private func submit() {
        guard canSubmit else { return }
        let sent = text
        onSubmit(text, due, priority)
        text = ""
        // After a tap on "添加" the keyboard can write the sent text back into the focused
        // field (Return does not hit this), so clear once more on the next run loop.
        Task { @MainActor in if text == sent { text = "" } }
        if !isPickingDate { focused = true }
    }
}

/// A chip that fills with the action color when selected (the dot hides then). With
/// `selectedBorder` (goal check-in) it is a capsule that gets a border and a check mark instead.
struct Chip: View {
    let title: String
    var systemImage: String?
    var dot: Color?
    let isSelected: Bool
    var selectedBorder: Color?
    /// Pale accent fill with accent text when selected, so the completion-time chips do not
    /// read as the due-date chips just below them (spec-completion-time).
    var soft = false
    let action: () -> Void

    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        let bordered = selectedBorder != nil
        Button(action: action) {
            HStack(spacing: 5) {
                if isSelected && bordered {
                    Image(systemName: "checkmark").font(.caption.weight(.bold))
                } else if let dot, !isSelected {
                    Circle().fill(dot).frame(width: 8, height: 8)
                }
                if let systemImage { Image(systemName: systemImage) }
                Text(title)
            }
            .font(.subheadline)
            .foregroundStyle(isSelected && soft ? Color.accentText : isSelected && !bordered ? Color.onGoalAction : .primary)
            .padding(.horizontal, 12)
            .frame(minHeight: 30)
            .background(background, in: RoundedRectangle(cornerRadius: bordered ? 15 : 12, style: .continuous))
            .overlay {
                if isSelected, let selectedBorder {
                    Capsule().strokeBorder(selectedBorder, lineWidth: 2)
                } else if isSelected && soft && contrast == .increased {
                    RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Color.accentText, lineWidth: 1)
                } else if !isSelected && contrast == .increased {
                    RoundedRectangle(cornerRadius: bordered ? 15 : 12, style: .continuous)
                        .strokeBorder(Color.goalInkSecondary, lineWidth: 1)
                }
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var background: Color {
        guard isSelected else { return .surfaceChip }
        if soft { return .accentSoft }
        return selectedBorder == nil ? .goalAction : .card
    }
}

extension QuickDate {
    /// Suffix of the chip accessibility identifiers.
    var identifier: String {
        switch self {
        case .today: "today"
        case .tomorrow: "tomorrow"
        case .nextMonday: "nextMonday"
        case .none: "none"
        }
    }
}

extension TaskPriority {
    /// Suffix of the chip accessibility identifiers.
    var identifier: String {
        switch self {
        case .high: "high"
        case .medium: "medium"
        case .low: "low"
        case .none: "none"
        }
    }
}

extension View {
    /// While a composer is in use the content behind it takes no taps: a touch there closes
    /// the composer instead of opening the task or note under the finger.
    func dismissesComposer(when active: Bool, _ dismiss: @escaping () -> Void) -> some View {
        overlay {
            if active {
                Color.clear
                    .contentShape(Rectangle())
                    .gesture(DragGesture(minimumDistance: 0).onEnded { _ in dismiss() })
                    .accessibilityHidden(true)
            }
        }
    }

    /// Dragging the composer card down closes it.
    func dragDownDismisses(_ dismiss: @escaping () -> Void) -> some View {
        simultaneousGesture(DragGesture(minimumDistance: 20).onEnded { value in
            if value.translation.height > 40 { dismiss() }
        })
    }
}
