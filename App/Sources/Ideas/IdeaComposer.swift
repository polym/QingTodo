import QingCore
import SwiftUI

/// The Ideas tab's bottom composer (ideas EXPERIENCE.md, Component Patterns "输入条"): text
/// only, no chips. Separate from the task `ComposerBar`, which is tied to dates and priorities.
struct IdeaComposer: View {
    @Binding var text: String
    var focused: FocusState<Bool>.Binding
    var accessibilityFocused: AccessibilityFocusState<Bool>.Binding
    let onSubmit: () -> Void

    @Environment(\.colorSchemeContrast) private var contrast

    private static let placeholder = "记下一闪而过的念头"
    private var canSubmit: Bool { QuickAdd.title(from: text) != nil }

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "sparkle")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.goalInkSecondary)
                .accessibilityHidden(true)
                .padding(.trailing, 6)
            // Vertical axis: Return types a newline instead of ending editing, so the keyboard
            // stays up for the next idea (same trick as `ComposerBar`).
            TextField(text: $text, prompt: Text(Self.placeholder).foregroundStyle(Color.textSecondary), axis: .vertical) {
                Text(Self.placeholder)
            }
            .lineLimit(1...4)
            .focused(focused)
            .accessibilityFocused(accessibilityFocused)
            .submitLabel(.done)
            .onChange(of: text) { _, new in
                guard new.contains("\n") else { return }
                text = new.replacingOccurrences(of: "\n", with: "")
                onSubmit()
            }
            .accessibilityIdentifier("ideaComposer")
            if focused.wrappedValue {
                Button { focused.wrappedValue = false } label: {
                    Image(systemName: "chevron.down")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.textSecondary)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .keyboardShortcut(.cancelAction)
                .accessibilityLabel("收起键盘")
                .accessibilityIdentifier("keyboardDone")
            }
            Button(action: onSubmit) {
                Image(systemName: "arrow.up")
                    .font(.body.weight(.bold))
                    .foregroundStyle(Color.onGoalAction)
                    .frame(width: 36, height: 36)
                    .background(Circle().fill(Color.goalAction))
                    .opacity(canSubmit ? 1 : 0.25)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(!canSubmit)
            .keyboardShortcut(.defaultAction)
            .accessibilityLabel("记下")
            .accessibilityIdentifier("ideaSend")
        }
        .padding(.leading, 15)
        .padding(.trailing, 4)
        .padding(.vertical, 2)
        .frame(minHeight: 50)
        .background(Color.card, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay {
            if contrast == .increased {
                RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Color.goalInkSecondary, lineWidth: 1)
            }
        }
        .shadow(color: Color(red: 24 / 255, green: 32 / 255, blue: 26 / 255).opacity(0.14), radius: 12, y: 8)
        .padding(.horizontal, 12)
        .padding(.bottom, 8)
    }
}
