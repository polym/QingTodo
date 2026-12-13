import Foundation
import QingCore
import SwiftData

/// Persistence operations shared by views. Domain rules live in QingCore.
@MainActor
enum TaskStore {
    static let modelTypes: [any PersistentModel.Type] = [
        TaskList.self, TaskItem.self, Subtask.self, GoalCheckIn.self, FocusSession.self, Habit.self, HabitCheckIn.self, Idea.self,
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
    /// or a counter goal has no valid target. A nil color takes the next one in the palette
    /// rotation.
    @discardableResult
    static func addGoal(
        named input: String, type: GoalType, targetInput: String, unitInput: String = "",
        color: GoalColor? = nil, icon: String? = nil, measure: GoalMeasure = .manual, in context: ModelContext
    ) throws -> TaskItem? {
        guard GoalRules.canCreate(name: input, type: type, targetInput: targetInput),
              let name = GoalRules.name(from: input) else { return nil }
        let list = try ensureGoalsList(in: context)
        let goals = (list.tasks ?? []).filter(\.isGoal)
        let goal = TaskItem(title: name, sortOrder: TaskQueries.nextSortOrder(after: goals))
        goal.kindRaw = TaskKind.goal.rawValue
        goal.goalTypeRaw = type.rawValue
        goal.goalTarget = type == .counter ? GoalRules.target(from: targetInput) : nil
        let focus = type == .counter && measure == .focus
        goal.goalUnit = focus ? GoalMeasure.focusUnit : type == .counter ? GoalRules.unit(from: unitInput) : nil
        goal.goalMeasureRaw = focus ? GoalMeasure.focus.rawValue : nil
        goal.goalColorRaw = (color ?? GoalPalette.defaultColor(existingGoalCount: goals.count)).rawValue
        goal.goalIcon = GoalPalette.icon(from: icon)
        context.insert(goal)
        goal.list = list
        return goal
    }

    /// Moves `goal` to `target`'s place among `goals` (in display order) and renumbers them.
    static func moveGoal(_ goal: TaskItem, to target: TaskItem, in goals: [TaskItem]) {
        guard let from = goals.firstIndex(where: { $0.id == goal.id }),
              let to = goals.firstIndex(where: { $0.id == target.id }), from != to else { return }
        var ordered = goals
        ordered.move(fromOffsets: [from], toOffset: to > from ? to + 1 : to)
        for (index, item) in ordered.enumerated() { item.sortOrder = index }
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

    /// Moves a check-in to another time, together with the task it generated. Returns the
    /// old time for undo; nil when nothing changed (same time, out of range, not movable).
    @discardableResult
    static func moveCheckIn(_ checkIn: GoalCheckIn, to date: Date, now: Date = .now, in context: ModelContext) throws -> Date? {
        guard let goal = checkIn.goal, date != checkIn.createdAt,
              CheckInRules.canMoveTime(checkIn, measure: goal.goalMeasure),
              goal.checkInTimeRange(now: now).contains(date)
        else { return nil }
        let original = checkIn.createdAt
        checkIn.createdAt = date
        let id = checkIn.id
        for task in try context.fetch(FetchDescriptor<TaskItem>(predicate: #Predicate { $0.sourceCheckInId == id })) {
            task.completedAt = date
            task.dueDate = Calendar.current.startOfDay(for: date)
        }
        return original
    }

    /// Moves a completed task's completion time; the due date stays (the plan, not what
    /// happened). Returns the old time for undo; nil when nothing changed (same time, later
    /// than now, or not a plain completed task, see `CompletionTime.canEdit`).
    @discardableResult
    static func moveCompletion(_ task: TaskItem, to date: Date, now: Date = .now) -> Date? {
        guard CompletionTime.canEdit(task), let original = task.completedAt, date != original,
              TimeMove.range(now: now).contains(date)
        else { return nil }
        task.completedAt = date
        return original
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
            title: CheckInRules.generatedTitle(goal: goal.title, amount: checkIn.amount, unit: goal.goalUnit),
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

    // MARK: Legacy data migration (ADR 0005)

    /// Brings data from older versions in line with the single-list model. Runs on every
    /// launch after `ensureInbox`; it finds nothing to do once the data is migrated.
    /// - User lists (also deleted ones) are merged into the Inbox, then removed.
    /// - Start dates are dropped: a task with only a start date gets it as its due date.
    static func migrateLegacyData(in context: ModelContext) throws {
        let inbox = try ensureInbox(in: context)
        try mergeUserLists(into: inbox, in: context)
        try dropStartDates(in: context)
    }

    private static func mergeUserLists(into inbox: TaskList, in context: ModelContext) throws {
        let userKind = ListKind.user.rawValue
        let lists = try context.fetch(FetchDescriptor<TaskList>(
            predicate: #Predicate { $0.kindRaw == userKind },
            sortBy: [SortDescriptor(\.sortOrder), SortDescriptor(\.createdAt)]
        ))
        guard !lists.isEmpty else { return }

        var nextOrder = TaskQueries.nextSortOrder(after: inbox.tasks ?? [])
        for list in lists {
            for task in (list.tasks ?? []).sorted(by: { $0.sortOrder < $1.sortOrder }) {
                // Tasks trashed with their list stay in the trash, now as loose tasks.
                task.deletedWithList = false
                task.sortOrder = nextOrder
                nextOrder += 1
                task.list = inbox
            }
        }
        try context.save()
        // Deleting a list cascades to its tasks, so only delete lists that are now empty.
        for list in lists where (list.tasks ?? []).isEmpty {
            context.delete(list)
        }
        try context.save()
    }

    private static func dropStartDates(in context: ModelContext) throws {
        let tasks = try context.fetch(FetchDescriptor<TaskItem>(predicate: #Predicate { $0.startDate != nil }))
        guard !tasks.isEmpty else { return }
        for task in tasks {
            if task.dueDate == nil { task.dueDate = task.startDate }
            task.startDate = nil
        }
        try context.save()
    }

    /// Restores a trashed task. A task without a live list goes to the Inbox.
    static func restoreTask(_ task: TaskItem, in context: ModelContext) throws {
        if task.list == nil || task.list?.deletedAt != nil {
            task.list = try ensureInbox(in: context)
        }
        task.restore()
    }

    /// Permanently deletes a trashed task.
    static func purge(_ task: TaskItem, in context: ModelContext) {
        context.delete(task)
    }

    /// Permanently deletes everything in the trash.
    static func emptyTrash(in context: ModelContext) throws {
        for task in try trashedTasks(in: context) { context.delete(task) }
        for habit in try trashedHabits(in: context) { context.delete(habit) }
        for subtask in try deletedSubtasks(in: context) { context.delete(subtask) }
        for idea in try deletedIdeas(in: context) { context.delete(idea) }
        try context.save()
    }

    /// Permanently deletes trash items older than the retention period (ADR 0003).
    static func purgeExpired(now: Date = .now, in context: ModelContext) throws {
        for task in try trashedTasks(in: context) where TrashRules.isExpired(deletedAt: task.deletedAt, now: now) {
            context.delete(task)
        }
        for habit in try trashedHabits(in: context) where TrashRules.isExpired(deletedAt: habit.deletedAt, now: now) {
            context.delete(habit)
        }
        for subtask in try deletedSubtasks(in: context) where TrashRules.isExpired(deletedAt: subtask.deletedAt, now: now) {
            context.delete(subtask)
        }
        for idea in try deletedIdeas(in: context) where TrashRules.isExpired(deletedAt: idea.deletedAt, now: now) {
            context.delete(idea)
        }
        let deletedCheckIns = try context.fetch(FetchDescriptor<GoalCheckIn>(predicate: #Predicate { $0.deletedAt != nil }))
        for checkIn in deletedCheckIns where TrashRules.isExpired(deletedAt: checkIn.deletedAt, now: now) {
            context.delete(checkIn)
        }
        try context.save()
    }

    private static func deletedIdeas(in context: ModelContext) throws -> [Idea] {
        try context.fetch(FetchDescriptor<Idea>(predicate: #Predicate { $0.deletedAt != nil }))
    }

    private static func deletedSubtasks(in context: ModelContext) throws -> [Subtask] {
        try context.fetch(FetchDescriptor<Subtask>(predicate: #Predicate { $0.deletedAt != nil }))
    }

    private static func trashedHabits(in context: ModelContext) throws -> [Habit] {
        try context.fetch(FetchDescriptor<Habit>(predicate: #Predicate { $0.deletedAt != nil }))
    }

    private static func trashedTasks(in context: ModelContext) throws -> [TaskItem] {
        try context.fetch(FetchDescriptor<TaskItem>(predicate: #Predicate { $0.deletedAt != nil }))
    }

    /// Creates a task at the bottom of `list`. Returns nil for blank input.
    @discardableResult
    static func addTask(
        titled input: String,
        to list: TaskList,
        in context: ModelContext,
        dueDate: Date? = nil,
        priority: TaskPriority = .none
    ) -> TaskItem? {
        guard let title = QuickAdd.title(from: input) else { return nil }
        let task = TaskItem(title: title, sortOrder: TaskQueries.nextSortOrder(after: list.tasks ?? []))
        task.dueDate = dueDate
        task.priority = priority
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
