import Foundation
import QingCore
import SwiftData

/// Persistence operations shared by views. Domain rules live in QingCore.
@MainActor
enum TaskStore {
    static let modelTypes: [any PersistentModel.Type] = [
        TaskList.self, TaskItem.self, Subtask.self, GoalCheckIn.self, FocusSession.self, Habit.self, HabitCheckIn.self,
    ]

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

    /// Returns the hidden list that holds goals and the tasks they generate, creating it once.
    @discardableResult
    static func ensureGoalsList(in context: ModelContext) throws -> TaskList {
        let goalsKind = ListKind.goals.rawValue
        let descriptor = FetchDescriptor<TaskList>(
            predicate: #Predicate { $0.kindRaw == goalsKind },
            sortBy: [SortDescriptor(\.createdAt)]
        )
        if let existing = try context.fetch(descriptor).first {
            return existing
        }
        let list = TaskList(name: "目标", kind: .goals)
        context.insert(list)
        try context.save()
        return list
    }

    /// Creates a goal at the bottom of the active goals. Returns nil when the name is blank
    /// or a counter goal has no valid target.
    @discardableResult
    static func addGoal(named input: String, type: GoalType, targetInput: String, in context: ModelContext) throws -> TaskItem? {
        guard GoalRules.canCreate(name: input, type: type, targetInput: targetInput),
              let name = GoalRules.name(from: input) else { return nil }
        let list = try ensureGoalsList(in: context)
        let goals = (list.tasks ?? []).filter(\.isGoal)
        let goal = TaskItem(title: name, sortOrder: TaskQueries.nextSortOrder(after: goals))
        goal.kindRaw = TaskKind.goal.rawValue
        goal.goalTypeRaw = type.rawValue
        goal.goalTarget = type == .counter ? GoalRules.target(from: targetInput) : nil
        context.insert(goal)
        goal.list = list
        return goal
    }

    // MARK: Counter check-ins

    /// Records a check-in and adds a matching completed task to today, in one step.
    /// Returns nil when the goal is not an open counter goal or the amount is not positive.
    @discardableResult
    static func checkIn(_ goal: TaskItem, amount: Int, at date: Date = .now, in context: ModelContext) throws -> GoalCheckIn? {
        guard goal.goalType == .counter, goal.isActiveOpen, amount > 0 else { return nil }
        let checkIn = GoalCheckIn(amount: amount, createdAt: date)
        context.insert(checkIn)
        checkIn.goal = goal
        try addGeneratedTask(for: checkIn, of: goal, in: context)
        return checkIn
    }

    /// Undoes a check-in: soft-deletes it and deletes its generated task.
    static func undoCheckIn(_ checkIn: GoalCheckIn, in context: ModelContext, at date: Date = .now) throws {
        checkIn.softDelete(at: date)
        let id = checkIn.id
        let generated = try context.fetch(FetchDescriptor<TaskItem>(predicate: #Predicate { $0.sourceCheckInId == id }))
        for task in generated { context.delete(task) }
    }

    /// Brings an undone check-in back together with a fresh generated task.
    static func restoreCheckIn(_ checkIn: GoalCheckIn, in context: ModelContext) throws {
        guard let goal = checkIn.goal else { return }
        checkIn.restore()
        try addGeneratedTask(for: checkIn, of: goal, in: context)
    }

    /// The check-in behind a generated task, if any.
    static func checkIn(generating task: TaskItem) -> GoalCheckIn? {
        guard let id = task.sourceCheckInId, let goalID = task.sourceGoalId else { return nil }
        let goal = task.list?.tasks?.first { $0.id == goalID }
        return goal?.checkIns?.first { $0.id == id }
    }

    // MARK: Finishing goals

    /// Marks a goal finished. Checklist goals also add a completed task to today, titled
    /// with the goal's name; counter goals already added one per check-in.
    static func completeGoal(_ goal: TaskItem, at date: Date = .now, in context: ModelContext) throws {
        guard goal.isGoal, goal.isActiveOpen, let type = goal.goalType else { return }
        goal.complete(at: date)
        guard GoalRules.generatesTaskOnCompletion(type) else { return }
        let list = try ensureGoalsList(in: context)
        let task = TaskItem(title: goal.title, sortOrder: TaskQueries.nextSortOrder(after: list.tasks ?? []))
        task.status = .completed
        task.completedAt = date
        task.dueDate = Calendar.current.startOfDay(for: date)
        task.sourceGoalId = goal.id
        context.insert(task)
        task.list = list
    }

    /// Back to in progress; the task its completion generated is deleted.
    static func reopenGoal(_ goal: TaskItem, in context: ModelContext) throws {
        guard goal.isGoal, goal.status == .completed else { return }
        goal.reopen()
        for task in try completionTasks(of: goal, in: context) { context.delete(task) }
    }

    /// Links of the tasks a goal generated, saved at delete so undo can put them back.
    struct GeneratedLink {
        let task: TaskItem
        let checkInID: UUID?
    }

    /// Soft-deletes a goal. The tasks it generated stay as plain completed tasks, so their
    /// links to the goal are cleared; the returned links let undo restore them.
    @discardableResult
    static func deleteGoal(_ goal: TaskItem, at date: Date = .now, in context: ModelContext) throws -> [GeneratedLink] {
        guard goal.isGoal else { return [] }
        let id: UUID? = goal.id
        let generated = try context.fetch(FetchDescriptor<TaskItem>(predicate: #Predicate { $0.sourceGoalId == id }))
        let links = generated.map { GeneratedLink(task: $0, checkInID: $0.sourceCheckInId) }
        for task in generated {
            task.sourceGoalId = nil
            task.sourceCheckInId = nil
        }
        goal.trash(at: date)
        return links
    }

    /// Undo of `deleteGoal`.
    static func restoreGoal(_ goal: TaskItem, links: [GeneratedLink]) {
        goal.restore()
        for link in links where link.task.modelContext != nil {
            link.task.sourceGoalId = goal.id
            link.task.sourceCheckInId = link.checkInID
        }
    }

    /// Renames a goal. Returns false for a blank name. Past generated tasks keep their titles.
    @discardableResult
    static func renameGoal(_ goal: TaskItem, to input: String) -> Bool {
        guard let name = GoalRules.name(from: input) else { return false }
        goal.title = name
        return true
    }

    /// The goal a generated task came from, if it still exists.
    static func sourceGoal(of task: TaskItem) -> TaskItem? {
        guard let id = task.sourceGoalId else { return nil }
        return task.list?.tasks?.first { $0.id == id && $0.isGoal && $0.deletedAt == nil }
    }

    /// The goal behind a task its completion generated (not a check-in task).
    static func goal(completedBy task: TaskItem) -> TaskItem? {
        guard task.sourceCheckInId == nil, let goalID = task.sourceGoalId else { return nil }
        return task.list?.tasks?.first { $0.id == goalID }
    }

    private static func completionTasks(of goal: TaskItem, in context: ModelContext) throws -> [TaskItem] {
        let id: UUID? = goal.id
        let tasks = try context.fetch(FetchDescriptor<TaskItem>(predicate: #Predicate { $0.sourceGoalId == id }))
        return tasks.filter { $0.sourceCheckInId == nil }
    }

    private static func addGeneratedTask(for checkIn: GoalCheckIn, of goal: TaskItem, in context: ModelContext) throws {
        let list = try ensureGoalsList(in: context)
        let task = TaskItem(
            title: CheckInRules.generatedTitle(goal: goal.title, amount: checkIn.amount),
            sortOrder: TaskQueries.nextSortOrder(after: list.tasks ?? [])
        )
        task.status = .completed
        task.completedAt = checkIn.createdAt
        task.dueDate = Calendar.current.startOfDay(for: checkIn.createdAt)
        task.sourceGoalId = goal.id
        task.sourceCheckInId = checkIn.id
        context.insert(task)
        task.list = list
    }

    /// Creates a user list at the bottom of the user lists. Returns nil for a blank name.
    @discardableResult
    static func addList(named input: String, icon: String?, in context: ModelContext) throws -> TaskList? {
        guard let name = ListRules.name(from: input) else { return nil }
        let userKind = ListKind.user.rawValue
        let existing = try context.fetch(FetchDescriptor<TaskList>(predicate: #Predicate { $0.kindRaw == userKind }))
        let nextOrder = (existing.map(\.sortOrder).max() ?? -1) + 1
        let list = TaskList(name: name, kind: .user, icon: icon, sortOrder: nextOrder)
        context.insert(list)
        return list
    }

    /// Renames and re-icons a user list. Returns false if nothing was changed.
    @discardableResult
    static func updateList(_ list: TaskList, name input: String, icon: String?) -> Bool {
        guard ListRules.isEditable(list.kind), let name = ListRules.name(from: input) else { return false }
        list.name = name
        list.icon = icon
        return true
    }

    /// Moves a user list and its tasks to the trash (ADR 0003). The Inbox cannot be deleted.
    @discardableResult
    static func deleteList(_ list: TaskList, at date: Date = .now) -> Bool {
        guard ListRules.isEditable(list.kind), list.deletedAt == nil else { return false }
        list.deletedAt = date
        ListDeletion.trashTasks(of: list.tasks ?? [], at: date)
        return true
    }

    /// Restores a trashed task. If its list is gone (deleted or missing) it goes to the Inbox.
    static func restoreTask(_ task: TaskItem, in context: ModelContext) throws {
        if task.list == nil || task.list?.deletedAt != nil {
            task.list = try ensureInbox(in: context)
        }
        task.restore()
    }

    /// Restores a deleted list together with the tasks that were trashed with it.
    static func restoreList(_ list: TaskList) {
        list.deletedAt = nil
        ListDeletion.restoreTasks(of: list.tasks ?? [])
    }

    /// Permanently deletes a trashed list (and its remaining tasks) or task.
    static func purge(_ list: TaskList, in context: ModelContext) {
        context.delete(list)
    }

    static func purge(_ task: TaskItem, in context: ModelContext) {
        context.delete(task)
    }

    /// Permanently deletes everything in the trash.
    static func emptyTrash(in context: ModelContext) throws {
        for list in try trashedLists(in: context) { context.delete(list) }
        for task in try trashedTasks(in: context) { context.delete(task) }
        for habit in try trashedHabits(in: context) { context.delete(habit) }
        for subtask in try deletedSubtasks(in: context) { context.delete(subtask) }
        try context.save()
    }

    /// Permanently deletes trash items older than the retention period (ADR 0003).
    static func purgeExpired(now: Date = .now, in context: ModelContext) throws {
        for list in try trashedLists(in: context) where TrashRules.isExpired(deletedAt: list.deletedAt, now: now) {
            context.delete(list)
        }
        for task in try trashedTasks(in: context) where TrashRules.isExpired(deletedAt: task.deletedAt, now: now) {
            context.delete(task)
        }
        for habit in try trashedHabits(in: context) where TrashRules.isExpired(deletedAt: habit.deletedAt, now: now) {
            context.delete(habit)
        }
        for subtask in try deletedSubtasks(in: context) where TrashRules.isExpired(deletedAt: subtask.deletedAt, now: now) {
            context.delete(subtask)
        }
        let deletedCheckIns = try context.fetch(FetchDescriptor<GoalCheckIn>(predicate: #Predicate { $0.deletedAt != nil }))
        for checkIn in deletedCheckIns where TrashRules.isExpired(deletedAt: checkIn.deletedAt, now: now) {
            context.delete(checkIn)
        }
        try context.save()
    }

    private static func deletedSubtasks(in context: ModelContext) throws -> [Subtask] {
        try context.fetch(FetchDescriptor<Subtask>(predicate: #Predicate { $0.deletedAt != nil }))
    }

    private static func trashedHabits(in context: ModelContext) throws -> [Habit] {
        try context.fetch(FetchDescriptor<Habit>(predicate: #Predicate { $0.deletedAt != nil }))
    }

    private static func trashedLists(in context: ModelContext) throws -> [TaskList] {
        try context.fetch(FetchDescriptor<TaskList>(predicate: #Predicate { $0.deletedAt != nil }))
    }

    private static func trashedTasks(in context: ModelContext) throws -> [TaskItem] {
        try context.fetch(FetchDescriptor<TaskItem>(predicate: #Predicate { $0.deletedAt != nil }))
    }

    /// Applies an `onMove` to user lists given in their current display order.
    static func moveUserLists(_ lists: [TaskList], from offsets: IndexSet, to destination: Int) {
        for (index, list) in Reorder.move(lists, from: offsets, to: destination).enumerated() {
            list.sortOrder = index
        }
    }

    /// Creates a task at the bottom of `list`. Returns nil for blank input.
    @discardableResult
    static func addTask(
        titled input: String,
        to list: TaskList,
        in context: ModelContext,
        dueDate: Date? = nil
    ) -> TaskItem? {
        guard let title = QuickAdd.title(from: input) else { return nil }
        let task = TaskItem(title: title, sortOrder: TaskQueries.nextSortOrder(after: list.tasks ?? []))
        task.dueDate = dueDate
        context.insert(task)
        task.list = list
        return task
    }

    /// Adds a subtask at the bottom of `task`. Returns nil for blank input or a finished task.
    @discardableResult
    static func addSubtask(titled input: String, to task: TaskItem, in context: ModelContext) -> Subtask? {
        guard SubtaskRules.isEditable(parent: task), let title = QuickAdd.title(from: input) else { return nil }
        let subtask = Subtask(title: title, sortOrder: SubtaskRules.nextSortOrder(after: task.subtasks ?? []))
        context.insert(subtask)
        subtask.task = task
        return subtask
    }
}
