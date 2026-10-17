import Foundation
import QingCore
import SwiftData

/// Persistence operations shared by views. Domain rules live in QingCore.
@MainActor
enum TaskStore {
    static let modelTypes: [any PersistentModel.Type] = [TaskList.self, TaskItem.self]

    static func makeContainer(inMemory: Bool = false) throws -> ModelContainer {
        let config = ModelConfiguration(isStoredInMemoryOnly: inMemory, cloudKitDatabase: .none)
        return try ModelContainer(for: Schema(modelTypes), configurations: config)
    }

    /// Returns the Inbox, creating it on first launch.
    @discardableResult
    static func ensureInbox(in context: ModelContext) throws -> TaskList {
        let inboxKind = ListKind.inbox.rawValue
        let descriptor = FetchDescriptor<TaskList>(
            predicate: #Predicate { $0.kindRaw == inboxKind },
            sortBy: [SortDescriptor(\.createdAt)]
        )
        if let existing = try context.fetch(descriptor).first {
            return existing
        }
        let inbox = TaskList(name: "收集箱", kind: .inbox)
        context.insert(inbox)
        try context.save()
        return inbox
    }

    /// Creates a task at the bottom of `list`. Returns nil for blank input.
    @discardableResult
    static func addTask(titled input: String, to list: TaskList, in context: ModelContext) -> TaskItem? {
        guard let title = QuickAdd.title(from: input) else { return nil }
        let task = TaskItem(title: title, sortOrder: TaskQueries.nextSortOrder(after: list.tasks ?? []))
        context.insert(task)
        task.list = list
        return task
    }
}
