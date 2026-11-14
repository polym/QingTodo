import Foundation
import QingCore
import SwiftData
import Testing
@testable import QingTodo

@MainActor
struct TaskStoreTests {
    let container: ModelContainer
    var context: ModelContext { container.mainContext }

    init() throws {
        container = try TaskStore.makeContainer(inMemory: true)
    }

    @Test func ensureInboxCreatesItOnce() throws {
        let first = try TaskStore.ensureInbox(in: context)
        let second = try TaskStore.ensureInbox(in: context)
        #expect(first.id == second.id)
        #expect(try context.fetchCount(FetchDescriptor<TaskList>()) == 1)
        #expect(first.kind == .inbox)
    }

    @Test func addTaskAppendsToBottomOfList() throws {
        let inbox = try TaskStore.ensureInbox(in: context)
        TaskStore.addTask(titled: "a", to: inbox, in: context)
        let b = TaskStore.addTask(titled: " b ", to: inbox, in: context)
        #expect(b?.title == "b")
        #expect(b?.sortOrder == 1)
        #expect(TaskQueries.openCount(inbox.tasks ?? []) == 2)
    }

    @Test func taskAddedFromTodayLandsInInboxAndShowsInToday() throws {
        let inbox = try TaskStore.ensureInbox(in: context)
        let today = Calendar.current.startOfDay(for: .now)
        let task = try #require(TaskStore.addTask(titled: "a", to: inbox, in: context, dueDate: today))
        #expect(task.list?.kind == .inbox)
        #expect(TodayQuery.groups([task], now: .now).today.count == 1)
    }

    @Test func blankInputAddsNothing() throws {
        let inbox = try TaskStore.ensureInbox(in: context)
        #expect(TaskStore.addTask(titled: "  ", to: inbox, in: context) == nil)
        #expect(inbox.tasks?.isEmpty ?? true)
    }

    @Test func addListAppendsAfterExistingUserLists() throws {
        let a = try #require(try TaskStore.addList(named: "购物", icon: "🛒", in: context))
        let b = try #require(try TaskStore.addList(named: " 学习 ", icon: nil, in: context))
        #expect(a.sortOrder == 0)
        #expect(b.sortOrder == 1)
        #expect(b.name == "学习")
        #expect(b.kind == .user)
    }

    @Test func blankListNameAddsNothing() throws {
        #expect(try TaskStore.addList(named: " ", icon: nil, in: context) == nil)
    }

    @Test func inboxCannotBeRenamedOrDeleted() throws {
        let inbox = try TaskStore.ensureInbox(in: context)
        #expect(!TaskStore.updateList(inbox, name: "别的", icon: nil))
        #expect(!TaskStore.deleteList(inbox))
        #expect(inbox.name == "收集箱")
        #expect(inbox.deletedAt == nil)
    }

    @Test func deletingListTrashesItsTasks() throws {
        let list = try #require(try TaskStore.addList(named: "购物", icon: nil, in: context))
        let task = try #require(TaskStore.addTask(titled: "牛奶", to: list, in: context))
        #expect(TaskStore.deleteList(list))
        #expect(list.deletedAt != nil)
        #expect(task.deletedAt == list.deletedAt)
        #expect(task.deletedWithList)
    }

    @Test func moveUserListsRewritesSortOrder() throws {
        let a = try #require(try TaskStore.addList(named: "a", icon: nil, in: context))
        let b = try #require(try TaskStore.addList(named: "b", icon: nil, in: context))
        let c = try #require(try TaskStore.addList(named: "c", icon: nil, in: context))
        TaskStore.moveUserLists([a, b, c], from: IndexSet(integer: 2), to: 0)
        #expect([c, a, b].map(\.sortOrder) == [0, 1, 2])
    }

    @Test func restoringListBringsBackOnlyTasksDeletedWithIt() throws {
        let list = try #require(try TaskStore.addList(named: "购物", icon: nil, in: context))
        let loose = try #require(TaskStore.addTask(titled: "旧", to: list, in: context))
        let kept = try #require(TaskStore.addTask(titled: "新", to: list, in: context))
        loose.trash(at: .now.addingTimeInterval(-60))
        TaskStore.deleteList(list)

        TaskStore.restoreList(list)
        #expect(list.deletedAt == nil)
        #expect(kept.deletedAt == nil)
        #expect(loose.deletedAt != nil)
    }

    @Test func restoringTaskOfDeletedListMovesItToInbox() throws {
        let inbox = try TaskStore.ensureInbox(in: context)
        let list = try #require(try TaskStore.addList(named: "购物", icon: nil, in: context))
        let task = try #require(TaskStore.addTask(titled: "牛奶", to: list, in: context))
        task.trash(at: .now)
        TaskStore.deleteList(list)

        try TaskStore.restoreTask(task, in: context)
        #expect(task.deletedAt == nil)
        #expect(task.list?.id == inbox.id)
    }

    @Test func purgeExpiredDeletesOnlyOldTrash() throws {
        let inbox = try TaskStore.ensureInbox(in: context)
        let old = try #require(TaskStore.addTask(titled: "旧", to: inbox, in: context))
        let recent = try #require(TaskStore.addTask(titled: "新", to: inbox, in: context))
        let live = try #require(TaskStore.addTask(titled: "活", to: inbox, in: context))
        old.trash(at: .now.addingTimeInterval(-31 * 86_400))
        recent.trash(at: .now.addingTimeInterval(-86_400))

        try TaskStore.purgeExpired(in: context)
        let titles = try context.fetch(FetchDescriptor<TaskItem>()).map(\.title).sorted()
        #expect(titles == [live.title, recent.title].sorted())
    }

    @Test func emptyTrashDeletesListsAndTasks() throws {
        let inbox = try TaskStore.ensureInbox(in: context)
        let list = try #require(try TaskStore.addList(named: "购物", icon: nil, in: context))
        TaskStore.addTask(titled: "牛奶", to: list, in: context)
        let loose = try #require(TaskStore.addTask(titled: "a", to: inbox, in: context))
        loose.trash(at: .now)
        TaskStore.deleteList(list)

        try TaskStore.emptyTrash(in: context)
        #expect(try context.fetchCount(FetchDescriptor<TaskItem>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<TaskList>()) == 1)
    }

    @Test func habitToggleKeepsOneCheckInPerDay() throws {
        let habit = try #require(try HabitStore.addHabit(named: "早起", icon: nil, in: context))
        #expect(HabitStore.toggle(habit, on: .now, in: context))
        #expect(habit.checkedDays == [HabitDay.key(for: .now)])
        #expect(HabitStore.toggle(habit, on: .now, in: context))
        #expect(habit.checkedDays.isEmpty)
    }

    @Test func habitCannotBeCheckedInTheFuture() throws {
        let habit = try #require(try HabitStore.addHabit(named: "早起", icon: nil, in: context))
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: .now)!
        #expect(!HabitStore.toggle(habit, on: tomorrow, in: context))
        #expect(habit.checkedDays.isEmpty)
    }

    @Test func expiredTrashedHabitIsPurged() throws {
        let habit = try #require(try HabitStore.addHabit(named: "早起", icon: nil, in: context))
        HabitStore.toggle(habit, on: .now, in: context)
        HabitStore.trash(habit, at: .now.addingTimeInterval(-31 * 86_400))
        try TaskStore.purgeExpired(in: context)
        #expect(try context.fetchCount(FetchDescriptor<Habit>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<HabitCheckIn>()) == 0)
    }

    @Test func addSubtaskAppendsToBottomAndIgnoresBlankInput() throws {
        let inbox = try TaskStore.ensureInbox(in: context)
        let task = try #require(TaskStore.addTask(titled: "搬家", to: inbox, in: context))
        TaskStore.addSubtask(titled: "打包", to: task, in: context)
        let second = TaskStore.addSubtask(titled: " 约车 ", to: task, in: context)
        #expect(TaskStore.addSubtask(titled: "  ", to: task, in: context) == nil)
        #expect(second?.title == "约车")
        #expect(SubtaskRules.visible(task.subtasks ?? []).map(\.title) == ["打包", "约车"])
        #expect(SubtaskRules.progress(task.subtasks ?? []) == SubtaskProgress(done: 0, total: 2))
    }

    @Test func subtasksCannotBeAddedToFinishedTasks() throws {
        let inbox = try TaskStore.ensureInbox(in: context)
        let task = try #require(TaskStore.addTask(titled: "搬家", to: inbox, in: context))
        task.complete(at: .now)
        #expect(TaskStore.addSubtask(titled: "打包", to: task, in: context) == nil)
        #expect(task.subtasks?.isEmpty ?? true)
    }

    @Test func subtasksDoNotCountTowardBadges() throws {
        let inbox = try TaskStore.ensureInbox(in: context)
        let task = try #require(TaskStore.addTask(titled: "搬家", to: inbox, in: context))
        TaskStore.addSubtask(titled: "打包", to: task, in: context)
        TaskStore.addSubtask(titled: "约车", to: task, in: context)
        #expect(TaskQueries.openCount(inbox.tasks ?? []) == 1)
    }

    @Test func purgingTaskDeletesItsSubtasks() throws {
        let inbox = try TaskStore.ensureInbox(in: context)
        let task = try #require(TaskStore.addTask(titled: "搬家", to: inbox, in: context))
        TaskStore.addSubtask(titled: "打包", to: task, in: context)
        task.trash(at: .now)
        try TaskStore.emptyTrash(in: context)
        #expect(try context.fetchCount(FetchDescriptor<Subtask>()) == 0)
    }

    @Test func purgeExpiredDeletesOnlyLongDeletedSubtasks() throws {
        let inbox = try TaskStore.ensureInbox(in: context)
        let task = try #require(TaskStore.addTask(titled: "搬家", to: inbox, in: context))
        let old = try #require(TaskStore.addSubtask(titled: "旧", to: task, in: context))
        let recent = try #require(TaskStore.addSubtask(titled: "新", to: task, in: context))
        TaskStore.addSubtask(titled: "活", to: task, in: context)
        old.softDelete(at: .now.addingTimeInterval(-31 * 86_400))
        recent.softDelete(at: .now.addingTimeInterval(-86_400))

        try TaskStore.purgeExpired(in: context)
        let titles = try context.fetch(FetchDescriptor<Subtask>()).map(\.title).sorted()
        #expect(titles == ["新", "活"].sorted())
    }

    @Test func restoringDeletedListKeepsSubtasksAsTheyWere() throws {
        let list = try #require(try TaskStore.addList(named: "生活", icon: nil, in: context))
        let task = try #require(TaskStore.addTask(titled: "搬家", to: list, in: context))
        let done = try #require(TaskStore.addSubtask(titled: "打包", to: task, in: context))
        TaskStore.addSubtask(titled: "约车", to: task, in: context)
        done.toggle()

        TaskStore.deleteList(list)
        TaskStore.restoreList(list)
        #expect(SubtaskRules.progress(task.subtasks ?? []) == SubtaskProgress(done: 1, total: 2))
    }

    @Test func completingUpdatesCountAndUndoRestoresIt() throws {
        let inbox = try TaskStore.ensureInbox(in: context)
        let task = try #require(TaskStore.addTask(titled: "a", to: inbox, in: context))
        task.complete(at: .now)
        #expect(TaskQueries.openCount(inbox.tasks ?? []) == 0)
        task.reopen()
        #expect(TaskQueries.openCount(inbox.tasks ?? []) == 1)
    }

    // MARK: Goals

    @Test func goalsListIsCreatedOnceAndIsNotAUserList() throws {
        let first = try TaskStore.ensureGoalsList(in: context)
        let second = try TaskStore.ensureGoalsList(in: context)
        #expect(first.id == second.id)
        #expect(first.kind == .goals)
        #expect(!ListRules.isEditable(first.kind))
    }

    @Test func addCounterGoalStoresTypeAndTarget() throws {
        let goal = try #require(try TaskStore.addGoal(named: " 跑步 ", type: .counter, targetInput: "100", in: context))
        #expect(goal.title == "跑步")
        #expect(goal.isGoal)
        #expect(goal.goalType == .counter)
        #expect(goal.goalTarget == 100)
        #expect(goal.list?.kind == .goals)
        #expect(goal.dueDate == nil && goal.startDate == nil)
    }

    @Test func addChecklistGoalHasNoTarget() throws {
        let goal = try #require(try TaskStore.addGoal(named: "装修", type: .checklist, targetInput: "5", in: context))
        #expect(goal.goalType == .checklist)
        #expect(goal.goalTarget == nil)
    }

    @Test func invalidGoalsAreNotCreated() throws {
        #expect(try TaskStore.addGoal(named: " ", type: .checklist, targetInput: "", in: context) == nil)
        #expect(try TaskStore.addGoal(named: "跑步", type: .counter, targetInput: "0", in: context) == nil)
        #expect(try context.fetchCount(FetchDescriptor<TaskItem>()) == 0)
    }

    @Test func goalsAppendInOrderAndStayOutOfTaskCenter() throws {
        let a = try #require(try TaskStore.addGoal(named: "a", type: .checklist, targetInput: "", in: context))
        let b = try #require(try TaskStore.addGoal(named: "b", type: .checklist, targetInput: "", in: context))
        #expect(b.sortOrder == a.sortOrder + 1)
        a.complete(at: .now)
        let groups = TodayQuery.taskCenter([a, b], now: .now)
        #expect(groups.isEmpty)
    }

    // MARK: Counter check-ins

    private func counterGoal(target: String = "100") throws -> TaskItem {
        try #require(try TaskStore.addGoal(named: "跑步", type: .counter, targetInput: target, in: context))
    }

    private func generatedTasks() throws -> [TaskItem] {
        try context.fetch(FetchDescriptor<TaskItem>()).filter(\.isGenerated)
    }

    @Test func checkInAddsProgressAndACompletedTaskForToday() throws {
        let goal = try counterGoal()
        let now = Date.now
        let checkIn = try #require(try TaskStore.checkIn(goal, amount: 5, at: now, in: context))
        #expect(goal.goalProgress == GoalProgress(done: 5, total: 100))
        let task = try #require(try generatedTasks().first)
        #expect(task.title == "跑步 +5")
        #expect(task.status == .completed)
        #expect(task.completedAt == now)
        #expect(task.dueDate == Calendar.current.startOfDay(for: now))
        #expect(task.sourceGoalId == goal.id)
        #expect(task.sourceCheckInId == checkIn.id)
        #expect(TaskStore.checkIn(generating: task)?.id == checkIn.id)
        #expect(TodayQuery.taskCenter([goal, task], now: now).completedToday.map(\.id) == [task.id])
    }

    @Test func twoCheckInsTheSameDayMakeTwoTasks() throws {
        let goal = try counterGoal()
        try TaskStore.checkIn(goal, amount: 3, in: context)
        try TaskStore.checkIn(goal, amount: 2, in: context)
        #expect(try generatedTasks().count == 2)
        #expect(goal.goalProgress.done == 5)
    }

    @Test func undoCheckInRemovesTaskAndProgressAndRestoreBringsThemBack() throws {
        let goal = try counterGoal()
        let checkIn = try #require(try TaskStore.checkIn(goal, amount: 30, in: context))
        try TaskStore.undoCheckIn(checkIn, in: context)
        try context.save()
        #expect(goal.goalProgress.done == 0)
        #expect(try generatedTasks().isEmpty)

        try TaskStore.restoreCheckIn(checkIn, in: context)
        #expect(goal.goalProgress.done == 30)
        #expect(try generatedTasks().map(\.sourceCheckInId) == [checkIn.id])
    }

    @Test func checkInsOnlyWorkOnOpenCounterGoals() throws {
        let goal = try counterGoal()
        #expect(try TaskStore.checkIn(goal, amount: 0, in: context) == nil)
        goal.complete(at: .now)
        #expect(try TaskStore.checkIn(goal, amount: 1, in: context) == nil)
        let checklist = try #require(try TaskStore.addGoal(named: "装修", type: .checklist, targetInput: "", in: context))
        #expect(try TaskStore.checkIn(checklist, amount: 1, in: context) == nil)
    }

    @Test func expiredUndoneCheckInsArePurged() throws {
        let goal = try counterGoal()
        let checkIn = try #require(try TaskStore.checkIn(goal, amount: 1, in: context))
        let old = Date.now.addingTimeInterval(-40 * 86_400)
        try TaskStore.undoCheckIn(checkIn, in: context, at: old)
        try TaskStore.purgeExpired(in: context)
        #expect(try context.fetchCount(FetchDescriptor<GoalCheckIn>()) == 0)
    }

    // MARK: Finishing goals

    @Test func finishingAChecklistGoalAddsATaskForTodayAndReopeningRemovesIt() throws {
        let goal = try #require(try TaskStore.addGoal(named: "装修", type: .checklist, targetInput: "", in: context))
        let item = try #require(TaskStore.addSubtask(titled: "刷墙", to: goal, in: context))
        item.toggle()
        // Checking every item does not finish the goal.
        #expect(goal.status == .open)

        try TaskStore.completeGoal(goal, in: context)
        #expect(goal.status == .completed)
        let task = try #require(try generatedTasks().first)
        #expect(task.title == "装修")
        #expect(task.status == .completed)
        #expect(task.sourceGoalId == goal.id && task.sourceCheckInId == nil)
        #expect(TaskStore.goal(completedBy: task)?.id == goal.id)
        #expect(!SubtaskRules.isEditable(parent: goal))

        try TaskStore.reopenGoal(goal, in: context)
        try context.save()
        #expect(goal.status == .open)
        #expect(try generatedTasks().isEmpty)
    }

    @Test func finishingACounterGoalAddsNoExtraTask() throws {
        let goal = try counterGoal()
        try TaskStore.checkIn(goal, amount: 4, in: context)
        try TaskStore.completeGoal(goal, in: context)
        #expect(goal.status == .completed)
        #expect(try generatedTasks().count == 1)
        try TaskStore.reopenGoal(goal, in: context)
        #expect(try generatedTasks().count == 1)
    }

    // MARK: Deleting and renaming goals

    @Test func deletingAGoalKeepsItsTasksAsPlainCompletedTasks() throws {
        let goal = try counterGoal()
        let checkIn = try #require(try TaskStore.checkIn(goal, amount: 2, in: context))
        let links = try TaskStore.deleteGoal(goal, in: context)
        #expect(goal.deletedAt != nil)
        let tasks = try context.fetch(FetchDescriptor<TaskItem>()).filter { !$0.isGoal }
        #expect(tasks.count == 1)
        #expect(tasks.first?.status == .completed)
        #expect(tasks.first?.sourceGoalId == nil && tasks.first?.sourceCheckInId == nil)
        #expect(TrashRules.looseTasks([goal]).isEmpty)

        TaskStore.restoreGoal(goal, links: links)
        #expect(goal.deletedAt == nil)
        #expect(tasks.first?.sourceGoalId == goal.id)
        #expect(tasks.first?.sourceCheckInId == checkIn.id)
        #expect(TaskStore.sourceGoal(of: try #require(tasks.first))?.id == goal.id)
    }

    @Test func deletedGoalIsNotTheSourceOfAnything() throws {
        let goal = try counterGoal()
        try TaskStore.checkIn(goal, amount: 1, in: context)
        let task = try #require(try generatedTasks().first)
        #expect(TaskStore.sourceGoal(of: task)?.id == goal.id)
        try TaskStore.deleteGoal(goal, in: context)
        #expect(TaskStore.sourceGoal(of: task) == nil)
        #expect(!task.isGenerated)
    }

    @Test func renameGoalIgnoresBlankNames() throws {
        let goal = try counterGoal()
        #expect(!TaskStore.renameGoal(goal, to: "  "))
        #expect(goal.title == "跑步")
        #expect(TaskStore.renameGoal(goal, to: " 晨跑 "))
        #expect(goal.title == "晨跑")
    }
}
