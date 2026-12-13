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

    @Test func moveGoalTakesTargetPlace() throws {
        let goals = try ["a", "b", "c"].map {
            try #require(try TaskStore.addGoal(named: $0, type: .checklist, targetInput: "", in: context))
        }
        TaskStore.moveGoal(goals[0], to: goals[2], in: goals)
        #expect(GoalRules.active(goals).map(\.title) == ["b", "c", "a"])
        let shown = GoalRules.active(goals)
        TaskStore.moveGoal(shown[2], to: shown[0], in: shown)
        #expect(GoalRules.active(goals).map(\.title) == ["a", "b", "c"])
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

    @Test func addTaskStoresDueDateAndPriority() throws {
        let inbox = try TaskStore.ensureInbox(in: context)
        let due = Calendar.current.startOfDay(for: .now)
        let task = try #require(TaskStore.addTask(titled: "交水费", to: inbox, in: context, dueDate: due, priority: .high))
        #expect(task.dueDate == due)
        #expect(task.priority == .high)
    }

    @Test func blankInputAddsNothing() throws {
        let inbox = try TaskStore.ensureInbox(in: context)
        #expect(TaskStore.addTask(titled: "  ", to: inbox, in: context) == nil)
        #expect(inbox.tasks?.isEmpty ?? true)
    }

    // MARK: Legacy data migration (ADR 0005)

    /// A user list as older versions created it.
    private func legacyList(_ name: String, sortOrder: Int, deletedAt: Date? = nil) -> TaskList {
        let list = TaskList(name: name, kind: .user, sortOrder: sortOrder)
        context.insert(list)
        list.deletedAt = deletedAt
        return list
    }

    private func legacyTask(_ title: String, in list: TaskList, sortOrder: Int) -> TaskItem {
        let task = TaskItem(title: title, sortOrder: sortOrder)
        context.insert(task)
        task.list = list
        return task
    }

    private func userListCount() throws -> Int {
        let userKind = ListKind.user.rawValue
        return try context.fetchCount(FetchDescriptor<TaskList>(predicate: #Predicate { $0.kindRaw == userKind }))
    }

    @Test func migrationMovesUserListTasksToTheEndOfTheInboxInListOrder() throws {
        let inbox = try TaskStore.ensureInbox(in: context)
        let existing = try #require(TaskStore.addTask(titled: "收集", to: inbox, in: context))
        let second = legacyList("学习", sortOrder: 1)
        let first = legacyList("购物", sortOrder: 0)
        let milk = legacyTask("牛奶", in: first, sortOrder: 1)
        let bread = legacyTask("面包", in: first, sortOrder: 0)
        let read = legacyTask("读书", in: second, sortOrder: 0)
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: .now)
        read.dueDate = tomorrow
        milk.complete(at: .now)
        TaskStore.addSubtask(titled: "全脂", to: bread, in: context)
        try context.save()

        try TaskStore.migrateLegacyData(in: context)

        #expect(try userListCount() == 0)
        let inboxTasks = (inbox.tasks ?? []).sorted { $0.sortOrder < $1.sortOrder }
        #expect(inboxTasks.map(\.title) == ["收集", "面包", "牛奶", "读书"])
        #expect(inboxTasks.map(\.sortOrder) == [0, 1, 2, 3])
        #expect(existing.sortOrder == 0)
        #expect(milk.status == .completed)
        #expect(read.dueDate == tomorrow)
        #expect(bread.subtasks?.count == 1)
    }

    @Test func migrationKeepsTasksOfDeletedListsInTheTrash() throws {
        let inbox = try TaskStore.ensureInbox(in: context)
        let deletedAt = Date.now.addingTimeInterval(-86_400)
        let list = legacyList("旧清单", sortOrder: 0, deletedAt: deletedAt)
        let task = legacyTask("旧任务", in: list, sortOrder: 0)
        ListDeletion.trashTasks(of: [task], at: deletedAt)
        try context.save()

        try TaskStore.migrateLegacyData(in: context)

        #expect(try userListCount() == 0)
        #expect(task.list?.id == inbox.id)
        #expect(task.deletedAt == deletedAt)
        #expect(!task.deletedWithList)
        #expect(TrashRules.looseTasks(inbox.tasks ?? []).map(\.title) == ["旧任务"])
    }

    @Test func migrationLeavesTheGoalsListAlone() throws {
        try TaskStore.ensureInbox(in: context)
        let goal = try #require(try TaskStore.addGoal(named: "阅读", type: .checklist, targetInput: "", in: context))
        try context.save()

        try TaskStore.migrateLegacyData(in: context)

        #expect(goal.list?.kind == .goals)
        #expect(try context.fetchCount(FetchDescriptor<TaskList>()) == 2)
    }

    @Test func migrationCanRunAgainWithoutChangingAnything() throws {
        let inbox = try TaskStore.ensureInbox(in: context)
        let list = legacyList("购物", sortOrder: 0)
        legacyTask("牛奶", in: list, sortOrder: 0)
        try context.save()

        try TaskStore.migrateLegacyData(in: context)
        try TaskStore.migrateLegacyData(in: context)

        #expect((inbox.tasks ?? []).map(\.title) == ["牛奶"])
        #expect(try context.fetchCount(FetchDescriptor<TaskItem>()) == 1)
    }

    @Test func migrationTurnsStartDatesIntoDueDatesOnlyWhenThereIsNoDueDate() throws {
        let inbox = try TaskStore.ensureInbox(in: context)
        let day1 = Calendar.current.startOfDay(for: .now)
        let day5 = try #require(Calendar.current.date(byAdding: .day, value: 4, to: day1))
        let startOnly = try #require(TaskStore.addTask(titled: "只有开始", to: inbox, in: context))
        startOnly.startDate = day1
        let both = try #require(TaskStore.addTask(titled: "两个都有", to: inbox, in: context, dueDate: day5))
        both.startDate = day1
        try context.save()

        try TaskStore.migrateLegacyData(in: context)

        #expect(startOnly.dueDate == day1 && startOnly.startDate == nil)
        #expect(both.dueDate == day5 && both.startDate == nil)
    }

    @Test func restoringTaskOfDeletedListMovesItToInbox() throws {
        let inbox = try TaskStore.ensureInbox(in: context)
        let list = legacyList("购物", sortOrder: 0, deletedAt: .now)
        let task = legacyTask("牛奶", in: list, sortOrder: 0)
        task.trash(at: .now)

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

    @Test func emptyTrashDeletesTrashedTasks() throws {
        let inbox = try TaskStore.ensureInbox(in: context)
        let loose = try #require(TaskStore.addTask(titled: "a", to: inbox, in: context))
        TaskStore.addTask(titled: "b", to: inbox, in: context)
        loose.trash(at: .now)

        try TaskStore.emptyTrash(in: context)
        #expect(try context.fetch(FetchDescriptor<TaskItem>()).map(\.title) == ["b"])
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

    @Test func newGoalsRotateColorsUnlessOneIsPickedAndKeepTheIcon() throws {
        let first = try #require(try TaskStore.addGoal(named: "读书", type: .counter, targetInput: "10", in: context))
        let second = try #require(try TaskStore.addGoal(named: "跑步", type: .counter, targetInput: "10", icon: " 🏃 ", in: context))
        let third = try #require(try TaskStore.addGoal(named: "喝水", type: .counter, targetInput: "8", color: .sky, in: context))
        #expect(first.goalColorRaw == "mint")
        #expect(second.goalColorRaw == "peach")
        #expect(third.goalColorRaw == "sky")
        #expect(first.goalIcon == nil)
        #expect(second.goalIcon == "🏃")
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

    @Test func movingACheckInMovesItsGeneratedTaskAndLogDay() throws {
        let goal = try counterGoal()
        let today = Calendar.current.startOfDay(for: .now)
        let now = today.addingTimeInterval(20 * 3600)
        goal.createdAt = today.addingTimeInterval(-3 * 86_400)
        let earlier = try #require(try TaskStore.checkIn(goal, amount: 3, at: today.addingTimeInterval(8 * 3600), in: context))
        let late = try #require(try TaskStore.checkIn(goal, amount: 5, at: now, in: context))
        let yesterday = today.addingTimeInterval(-86_400 + 22 * 3600)

        let original = try TaskStore.moveCheckIn(late, to: yesterday, now: now, in: context)

        #expect(original == now)
        #expect(late.createdAt == yesterday)
        let task = try #require(try generatedTasks().first { $0.sourceCheckInId == late.id })
        #expect(task.completedAt == yesterday)
        #expect(task.dueDate == today.addingTimeInterval(-86_400))
        let days = CheckInRules.logByDay(goal.checkIns ?? [])
        #expect(days.map(\.day) == [today, today.addingTimeInterval(-86_400)])
        #expect(days.map(\.total) == [3, 5])
        #expect(days[0].entries.first?.before == 5)
        #expect(goal.goalProgress.done == 8)
        #expect(earlier.createdAt == today.addingTimeInterval(8 * 3600))
        #expect(CheckInRules.dailyTotals(goal.checkIns ?? [], days: 2, now: now).map(\.total) == [5, 3])
        #expect(CheckInRules.pace(goal.checkIns ?? [], target: 100, isOpen: true, now: now)?.dailyAverage == 4)

        // Moving the morning one too empties today's group.
        try TaskStore.moveCheckIn(earlier, to: yesterday.addingTimeInterval(-3600), now: now, in: context)
        #expect(CheckInRules.logByDay(goal.checkIns ?? []).map(\.day) == [today.addingTimeInterval(-86_400)])
    }

    @Test func movingBackToTheReturnedTimeUndoesTheMove() throws {
        let goal = try counterGoal()
        let now = Date.now
        goal.createdAt = now.addingTimeInterval(-5 * 86_400)
        let checkIn = try #require(try TaskStore.checkIn(goal, amount: 5, at: now, in: context))
        let original = try #require(try TaskStore.moveCheckIn(checkIn, to: now.addingTimeInterval(-2 * 86_400), now: now, in: context))
        try TaskStore.moveCheckIn(checkIn, to: original, now: now, in: context)
        #expect(checkIn.createdAt == now)
        let task = try #require(try generatedTasks().first)
        #expect(task.completedAt == now)
        #expect(task.dueDate == Calendar.current.startOfDay(for: now))
    }

    // MARK: Completion time (slice 57)

    private func completedTask(at date: Date, due: Date? = nil) throws -> TaskItem {
        let inbox = try TaskStore.ensureInbox(in: context)
        let task = try #require(TaskStore.addTask(titled: "交周报", to: inbox, in: context, dueDate: due))
        task.complete(at: date)
        return task
    }

    @Test func movingACompletionKeepsTheDueDateAndMovesTheCalendarDay() throws {
        let today = Calendar.current.startOfDay(for: .now)
        let yesterday = today.addingTimeInterval(-86_400)
        let now = today.addingTimeInterval(14 * 3600)
        let task = try completedTask(at: today.addingTimeInterval(9 * 3600), due: today)
        let lastNight = yesterday.addingTimeInterval(22 * 3600)

        let original = TaskStore.moveCompletion(task, to: lastNight, now: now)

        #expect(original == today.addingTimeInterval(9 * 3600))
        #expect(task.completedAt == lastNight)
        #expect(task.dueDate == today)
        #expect(CalendarReview.completed(on: yesterday, from: [task]).count == 1)
        #expect(CalendarReview.completed(on: today, from: [task]).isEmpty)
        #expect(CalendarReview.counts(from: [task]) == [yesterday: 1])
        #expect(TodayQuery.taskCenter([task], now: now).completedToday.isEmpty)

        // Back to the returned time undoes it, and today shows the task again.
        TaskStore.moveCompletion(task, to: try #require(original), now: now)
        #expect(task.completedAt == today.addingTimeInterval(9 * 3600))
        #expect(TodayQuery.taskCenter([task], now: now).completedToday.count == 1)
    }

    @Test func movingACompletionToBeforeTheTaskExistedIsAllowed() throws {
        let now = Date.now
        let task = try completedTask(at: now)
        let lastMonth = now.addingTimeInterval(-30 * 86_400)
        #expect(TaskStore.moveCompletion(task, to: lastMonth, now: now) != nil)
        #expect(task.completedAt == lastMonth)
    }

    @Test func completionTimeLaterThanNowOrUnchangedIsNotWritten() throws {
        let now = Date.now
        let done = now.addingTimeInterval(-3600)
        let task = try completedTask(at: done)
        #expect(TaskStore.moveCompletion(task, to: now.addingTimeInterval(60), now: now) == nil)
        #expect(TaskStore.moveCompletion(task, to: done, now: now) == nil)
        #expect(task.completedAt == done)
    }

    @Test func onlyPlainCompletedTasksMoveTheirCompletion() throws {
        let now = Date.now
        let earlier = now.addingTimeInterval(-86_400)
        let inbox = try TaskStore.ensureInbox(in: context)
        let open = try #require(TaskStore.addTask(titled: "open", to: inbox, in: context))
        let wontDo = try #require(TaskStore.addTask(titled: "wont", to: inbox, in: context))
        wontDo.status = .wontDo
        let trashed = try completedTask(at: now)
        trashed.trash(at: now)
        let checklist = try #require(try TaskStore.addGoal(named: "清单", type: .checklist, targetInput: "", in: context))
        try TaskStore.completeGoal(checklist, at: now, in: context)
        let counter = try counterGoal()
        try TaskStore.checkIn(counter, amount: 1, at: now, in: context)

        for task in [open, wontDo, trashed, checklist] + (try generatedTasks()) {
            #expect(TaskStore.moveCompletion(task, to: earlier, now: now) == nil, "\(task.title)")
        }
        #expect(try generatedTasks().allSatisfy { $0.completedAt == now })
        #expect(checklist.completedAt == now)
    }

    @Test func checkInTimeOutsideTheRangeIsRejected() throws {
        let goal = try counterGoal()
        let now = Date.now
        let created = now.addingTimeInterval(-5 * 86_400)
        goal.createdAt = created
        let checkIn = try #require(try TaskStore.checkIn(goal, amount: 5, at: now, in: context))
        // Before the goal was created is allowed: history can be backfilled.
        let beforeStart = Calendar.current.startOfDay(for: created).addingTimeInterval(-60)
        #expect(try TaskStore.moveCheckIn(checkIn, to: beforeStart, now: now, in: context) != nil)
        try TaskStore.moveCheckIn(checkIn, to: now, now: now, in: context)
        #expect(try TaskStore.moveCheckIn(checkIn, to: now.addingTimeInterval(60), now: now, in: context) == nil)
        #expect(try TaskStore.moveCheckIn(checkIn, to: now, now: now, in: context) == nil)
        goal.complete(at: now.addingTimeInterval(-86_400))
        #expect(try TaskStore.moveCheckIn(checkIn, to: now.addingTimeInterval(-3600), now: now, in: context) == nil)
        #expect(checkIn.createdAt == now)
        #expect(try generatedTasks().first?.completedAt == now)
    }

    @Test func undoneAndFocusCheckInsKeepTheirTime() throws {
        let goal = try counterGoal()
        let now = Date.now
        goal.createdAt = now.addingTimeInterval(-5 * 86_400)
        let undone = try #require(try TaskStore.checkIn(goal, amount: 5, at: now, in: context))
        try TaskStore.undoCheckIn(undone, in: context)
        #expect(try TaskStore.moveCheckIn(undone, to: now.addingTimeInterval(-86_400), now: now, in: context) == nil)
        let focus = try #require(try TaskStore.checkIn(goal, amount: 25, at: now, in: context))
        goal.goalMeasureRaw = GoalMeasure.focus.rawValue
        #expect(try TaskStore.moveCheckIn(focus, to: now.addingTimeInterval(-86_400), now: now, in: context) == nil)
        #expect(focus.createdAt == now)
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
