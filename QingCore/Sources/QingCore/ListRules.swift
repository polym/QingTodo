import Foundation

public enum ListRules {
    public static let maxNameLength = 50

    /// Normalized list name, or `nil` if the input is blank.
    public static func name(from input: String) -> String? {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : String(trimmed.prefix(maxNameLength))
    }

    /// Only user lists can be renamed, re-iconed, reordered or deleted.
    public static func isEditable(_ kind: ListKind) -> Bool {
        kind == .user
    }

    /// Emoji offered in the list editor.
    public static let iconChoices = ["📦", "📖", "🦄", "🏃", "🛒", "💼", "🏠", "✈️", "🎯", "💡", "🎵", "❤️"]
}

public enum Reorder {
    /// Applies a SwiftUI `onMove` (offsets, destination) to an array.
    public static func move<T>(_ items: [T], from offsets: IndexSet, to destination: Int) -> [T] {
        let moving = offsets.map { items[$0] }
        var result = items.enumerated().filter { !offsets.contains($0.offset) }.map(\.element)
        let insertAt = destination - offsets.filter { $0 < destination }.count
        result.insert(contentsOf: moving, at: insertAt)
        return result
    }
}

public enum ListDeletion {
    /// Moves a deleted list's tasks to the trash. Tasks already in the trash keep
    /// their own deletion so restoring the list does not bring them back.
    public static func trashTasks(of tasks: some Sequence<some TaskRecord>, at date: Date) {
        for task in tasks where task.deletedAt == nil {
            task.deletedAt = date
            task.deletedWithList = true
        }
    }
}
