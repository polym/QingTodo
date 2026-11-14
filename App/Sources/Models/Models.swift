import Foundation
import QingCore
import SwiftData

// Models follow CloudKit constraints (ADR 0002): every property has a default or is
// optional, no unique attributes, optional relationships with inverses, soft deletes.

@Model
final class TaskList {
    var id: UUID = UUID()
    var name: String = ""
    var icon: String?
    var kindRaw: String = ListKind.user.rawValue
    var sortOrder: Int = 0
    var folderId: UUID?
    /// Whether the "Completed" group at the bottom of this list is collapsed (ADR 0004).
    var completedCollapsed: Bool = true
    /// Hides the "Completed" group entirely (More menu).
    var hideCompleted: Bool = false
    var sortModeRaw: String = TaskSort.manual.rawValue

    var sortMode: TaskSort {
        get { TaskSort(storedValue: sortModeRaw) }
        set { sortModeRaw = newValue.rawValue }
    }
    var createdAt: Date = Date()
    var deletedAt: Date?

    @Relationship(deleteRule: .cascade, inverse: \TaskItem.list)
    var tasks: [TaskItem]? = []

    var kind: ListKind {
        get { ListKind(rawValue: kindRaw) ?? .user }
        set { kindRaw = newValue.rawValue }
    }

    init(name: String, kind: ListKind, icon: String? = nil, sortOrder: Int = 0) {
        self.name = name
        self.kindRaw = kind.rawValue
        self.icon = icon
        self.sortOrder = sortOrder
    }
}

/// A daily habit. Archived habits are hidden from the list; deleted ones sit in the trash.
@Model
final class Habit {
    var id: UUID = UUID()
    var name: String = ""
    var icon: String?
    var sortOrder: Int = 0
    var createdAt: Date = Date()
    var archivedAt: Date?
    var deletedAt: Date?

    @Relationship(deleteRule: .cascade, inverse: \HabitCheckIn.habit)
    var checkIns: [HabitCheckIn]? = []

    /// Checked days as "yyyy-MM-dd" keys.
    var checkedDays: Set<String> { Set((checkIns ?? []).map(\.day)) }

    init(name: String, icon: String?, sortOrder: Int) {
        self.name = name
        self.icon = icon
        self.sortOrder = sortOrder
    }
}

/// One checked day. At most one per habit per day, enforced by `HabitStore.toggle`.
@Model
final class HabitCheckIn {
    var id: UUID = UUID()
    var day: String = ""
    var createdAt: Date = Date()
    var habit: Habit?

    init(day: String) {
        self.day = day
    }
}

/// A focus phase that ran to completion. Abandoned focus is not recorded.
@Model
final class FocusSession {
    var id: UUID = UUID()
    var taskId: UUID?
    var startedAt: Date = Date()
    var endedAt: Date = Date()
    var durationSeconds: Int = 0

    init(taskId: UUID?, startedAt: Date, endedAt: Date, durationSeconds: Int) {
        self.taskId = taskId
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.durationSeconds = durationSeconds
    }
}

@Model
final class TaskItem: TaskRecord {
    var id: UUID = UUID()
    var title: String = ""
    var note: String = ""
    var statusRaw: String = TaskStatus.open.rawValue
    var startDate: Date?
    var dueDate: Date?
    var priorityRaw: Int = 0
    var sortOrder: Int = 0
    var createdAt: Date = Date()
    var completedAt: Date?
    var deletedAt: Date?
    var deletedWithList: Bool = false
    /// Whether this task's subtasks are shown under its row on list pages.
    var subtasksExpanded: Bool = false
    /// "task" or "goal" (see `TaskKind`). Goals live in the hidden goals list.
    var kindRaw: String = TaskKind.task.rawValue
    /// Goal type ("counter" / "checklist"), set once at creation. Nil for tasks.
    var goalTypeRaw: String?
    /// Target total of a counter goal.
    var goalTarget: Int?

    var list: TaskList?

    @Relationship(deleteRule: .cascade, inverse: \Subtask.task)
    var subtasks: [Subtask]? = []

    var status: TaskStatus {
        get { TaskStatus(rawValue: statusRaw) ?? .open }
        set { statusRaw = newValue.rawValue }
    }

    var priority: TaskPriority {
        get { TaskPriority(storedValue: priorityRaw) }
        set { priorityRaw = newValue.rawValue }
    }

    var isGoal: Bool { kindRaw == TaskKind.goal.rawValue }
    var goalType: GoalType? { goalTypeRaw.flatMap(GoalType.init(rawValue:)) }

    init(title: String, sortOrder: Int) {
        self.title = title
        self.sortOrder = sortOrder
    }
}

/// A checklist item under a task. Its visibility follows the task's; its own
/// `deletedAt` is only set when the subtask itself is deleted.
@Model
final class Subtask: SubtaskRecord {
    var id: UUID = UUID()
    var title: String = ""
    var isDone: Bool = false
    var sortOrder: Int = 0
    var createdAt: Date = Date()
    var deletedAt: Date?

    var task: TaskItem?

    init(title: String, sortOrder: Int) {
        self.title = title
        self.sortOrder = sortOrder
    }
}
