import QingCore
import SwiftData
import SwiftUI

/// Edits a task's title, note, dates and priority. Changes apply directly to the model.
struct TaskDetailView: View {
    @Environment(\.dismiss) private var dismiss
    @Bindable var task: TaskItem

    @State private var title: String = ""
    @State private var feedback = CompletionFeedback()
    @FocusState private var subtaskFocus: UUID?

    var body: some View {
        Form {
            Section {
                TextField("标题", text: $title, axis: .vertical)
                    .font(.headline)
                    .onSubmit(commitTitle)
                    .accessibilityIdentifier("detailTitle")
                TextField("备注", text: $task.note, axis: .vertical)
                    .lineLimit(3...10)
            }

            SubtaskSection(task: task, feedback: feedback, focus: $subtaskFocus)

            Section {
                OptionalDateRow(title: "开始日期", date: $task.startDate)
                OptionalDateRow(title: "截止日期", date: $task.dueDate)
            }

            Section {
                Picker("优先级", selection: $task.priority) {
                    ForEach(TaskPriority.allCases, id: \.self) { Text($0.title).tag($0) }
                }
            }
        }
        .navigationTitle("任务详情")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    if task.status == .open {
                        Button("放弃", systemImage: "xmark.circle") {
                            task.markWontDo()
                            dismiss()
                        }
                    }
                    Button("删除", systemImage: "trash", role: .destructive) {
                        task.trash(at: .now)
                        dismiss()
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
                .accessibilityLabel("更多操作")
            }
        }
        .modifier(UndoToastOverlay(feedback: feedback))
        .onAppear { title = task.title }
        .onDisappear(perform: commitTitle)
    }

    /// Saves the edited title; a blank title reverts to the previous one.
    private func commitTitle() {
        if let normalized = QuickAdd.title(from: title) {
            task.title = normalized
        }
        title = task.title
    }
}

/// A toggle that reveals a date picker; turning it off clears the date.
private struct OptionalDateRow: View {
    let title: String
    @Binding var date: Date?

    var body: some View {
        Toggle(title, isOn: Binding(
            get: { date != nil },
            set: { date = $0 ? Calendar.current.startOfDay(for: .now) : nil }
        ))
        if let value = date {
            DatePicker(
                title,
                selection: Binding(get: { value }, set: { date = $0 }),
                displayedComponents: .date
            )
            .datePickerStyle(.graphical)
            .labelsHidden()
        }
    }
}
