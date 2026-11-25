import QingCore
import SwiftUI

/// Opened by tapping a note (ideas EXPERIENCE.md, Component Patterns "操作面板"): the text,
/// editable in place, and what can be done with the idea in its current status.
struct IdeaActionSheet: View {
    let idea: Idea
    let color: GoalColor
    let now: Date
    let onAction: (IdeaAction) -> Void

    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.colorSchemeContrast) private var contrast
    @State private var draft: String
    /// The text when the sheet opened. Edits are written as typed, so deleting everything
    /// one key at a time would otherwise leave the last character behind. State, not a let:
    /// the view is re-created on every edit and would read the half-deleted text again.
    @State private var original: String
    @State private var contentHeight: CGFloat = 300
    @State private var detent: PresentationDetent = .large
    @FocusState private var editing: Bool

    init(idea: Idea, color: GoalColor, now: Date, onAction: @escaping (IdeaAction) -> Void) {
        self.idea = idea
        self.color = color
        self.now = now
        self.onAction = onAction
        _draft = State(initialValue: idea.text)
        _original = State(initialValue: idea.text)
    }

    private var actions: [IdeaAction] { IdeaRules.actions(for: idea.status) }
    /// "转入收集箱" gets its own full-width button above the others.
    private var otherActions: [IdeaAction] { actions.filter { $0 != .convert } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                quote
                buttons
            }
            .padding(.horizontal, 16)
            .padding(.top, 22)
            .padding(.bottom, 12)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height in
                // Measured before the sheet settles and when the text size changes, never
                // while editing, so the sheet does not jump under the keyboard.
                guard !editing else { return }
                contentHeight = height
                detent = .height(sheetHeight)
            }
        }
        .scrollBounceBehavior(.basedOnSize)
        .presentationDetents([.height(sheetHeight), .large], selection: $detent)
        .presentationDragIndicator(.visible)
        .onChange(of: editing) { _, isEditing in
            if isEditing { detent = .large } else { restoreIfBlank() }
        }
        .onDisappear(perform: restoreIfBlank)
        .accessibilityIdentifier("ideaSheet")
    }

    /// A blank text is never saved: ending the edit or closing the sheet puts back the text
    /// the sheet opened with.
    private func restoreIfBlank() {
        guard QuickAdd.title(from: draft) == nil else { return }
        draft = original
        idea.text = original
        AccessibilityNotification.Announcement("内容不能为空，已恢复").post()
    }

    private var sheetHeight: CGFloat {
        min(contentHeight + 20, (UIScreen.main.bounds.height * 0.9).rounded())
    }

    private var quote: some View {
        VStack(alignment: .leading, spacing: 6) {
            TextField("闪念内容", text: $draft, axis: .vertical)
                .font(.body.weight(.bold))
                .foregroundStyle(Color.goalInk)
                .focused($editing)
                .submitLabel(.done)
                .onChange(of: draft) { _, new in
                    if new.contains("\n") {
                        draft = new.replacingOccurrences(of: "\n", with: "")
                        editing = false
                        return
                    }
                    // Written as typed; a blank draft leaves the saved text alone.
                    if let text = QuickAdd.title(from: new) { idea.text = text }
                }
                .accessibilityLabel("闪念内容")
                .accessibilityValue(draft)
                .accessibilityIdentifier("ideaSheetText")
            HStack(spacing: 0) {
                Text(IdeaRules.accessibilityValue(idea, now: now))
                Text(" · 轻点文字可以修改").accessibilityHidden(true)
            }
            .font(.caption)
            .foregroundStyle(Color.goalInkSecondary)
        }
        .padding(13)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.surfaceChip, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private var buttons: some View {
        VStack(spacing: 8) {
            if actions.contains(.convert) { button(.convert) }
            if typeSize.isAccessibilitySize || otherActions.count == 1 {
                VStack(spacing: 8) { ForEach(otherActions, id: \.self, content: button) }
            } else {
                HStack(alignment: .top, spacing: 8) { ForEach(otherActions, id: \.self, content: button) }
            }
        }
    }

    private func button(_ action: IdeaAction) -> some View {
        Button { onAction(action) } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text(title(action))
                    .font(.subheadline.weight(.heavy))
                    .foregroundStyle(titleColor(action))
                if let caption = caption(action) {
                    Text(caption)
                        .font(.caption)
                        .foregroundStyle(action == .convert ? Color.actionCaption : Color.textSecondary)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .padding(.horizontal, 12)
            .padding(.vertical, 11)
            .background(action == .convert ? Color.goalAction : Color.surfaceChip, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay {
                if contrast == .increased {
                    RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Color.goalInkSecondary, lineWidth: 1)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title(action))
        .accessibilityIdentifier(identifier(action))
    }

    private func titleColor(_ action: IdeaAction) -> Color {
        switch action {
        case .convert: .onGoalAction
        case .delete: .destructiveText
        default: .primary
        }
    }

    private func title(_ action: IdeaAction) -> String {
        switch action {
        case .convert: "转入收集箱"
        case .keep: "留着"
        case .restore: "改回待整理"
        case .delete: "删除"
        }
    }

    private func caption(_ action: IdeaAction) -> String? {
        switch action {
        case .convert: "变成一条没有日期的任务，这条闪念留着并标记"
        case .keep: "不是任务，但想留下"
        case .restore: nil
        case .delete: "可以撤销"
        }
    }

    private func identifier(_ action: IdeaAction) -> String {
        switch action {
        case .convert: "ideaConvert"
        case .keep: "ideaKeep"
        case .restore: "ideaRestore"
        case .delete: "ideaDelete"
        }
    }
}
