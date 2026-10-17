import QingCore
import SwiftData
import SwiftUI

/// Won't-do tasks from every list, grouped by list. "Clear all" moves them to the trash (ADR 0003).
struct WontDoView: View {
    @Query(filter: #Predicate<TaskItem> { $0.statusRaw == "wont_do" && $0.deletedAt == nil })
    private var tasks: [TaskItem]

    @State private var isConfirmingClear = false

    private struct ListGroup: Identifiable {
        let id: UUID?
        let name: String
        let order: Int
        let tasks: [TaskItem]
    }

    /// Tasks grouped by list, in drawer order with the Inbox first.
    private var groups: [ListGroup] {
        let byList: [UUID?: [TaskItem]] = Dictionary(grouping: tasks) { $0.list?.id }
        var result: [ListGroup] = []
        for (id, members) in byList {
            let list: TaskList? = members.first?.list
            let order: Int = list?.kind == .inbox ? -1 : (list?.sortOrder ?? Int.max)
            let sorted: [TaskItem] = members.sorted { $0.sortOrder < $1.sortOrder }
            result.append(ListGroup(id: id, name: list?.name ?? "收集箱", order: order, tasks: sorted))
        }
        return result.sorted { $0.order < $1.order }
    }

    var body: some View {
        Group {
            if tasks.isEmpty {
                ContentUnavailableView(
                    "没有已放弃的任务",
                    systemImage: "xmark.circle",
                    description: Text("左滑任务选择“放弃”，任务会出现在这里")
                )
            } else {
                List {
                    ForEach(groups) { group in
                        Section(group.name) {
                            ForEach(group.tasks) { task in
                                Text(task.title)
                                    .foregroundStyle(Color.textSecondary)
                                    .accessibilityIdentifier("wontDoRow")
                                    .swipeActions(edge: .trailing) {
                                        Button("删除", systemImage: "trash", role: .destructive) {
                                            withAnimation { task.trash(at: .now) }
                                        }
                                    }
                                    .swipeActions(edge: .leading) {
                                        Button("恢复", systemImage: "arrow.uturn.backward") {
                                            withAnimation { task.reopen() }
                                        }
                                        .tint(.accentColor)
                                    }
                            }
                        }
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
                .pageBackground()
            }
        }
        .navigationTitle("已放弃")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("清空") { isConfirmingClear = true }
                    .disabled(tasks.isEmpty)
                    .accessibilityIdentifier("clearWontDo")
            }
        }
        .confirmationDialog("清空已放弃？", isPresented: $isConfirmingClear, titleVisibility: .visible) {
            Button("移到垃圾桶", role: .destructive) {
                withAnimation { WontDo.clearAll(tasks, at: .now) }
            }
        } message: {
            Text("这些任务会移到垃圾桶，30 天内可以恢复。")
        }
    }
}

/// Deleted lists and individually deleted tasks. Items are purged after 30 days.
struct TrashView: View {
    @Environment(\.modelContext) private var context
    @Query(filter: #Predicate<TaskList> { $0.deletedAt != nil }, sort: \TaskList.deletedAt, order: .reverse)
    private var lists: [TaskList]
    @Query(filter: #Predicate<TaskItem> { $0.deletedAt != nil })
    private var tasks: [TaskItem]
    @Query(filter: #Predicate<Habit> { $0.deletedAt != nil }, sort: \Habit.deletedAt, order: .reverse)
    private var habits: [Habit]

    let now: Date

    @State private var isConfirmingEmpty = false

    private var looseTasks: [TaskItem] { TrashRules.looseTasks(tasks) }

    var body: some View {
        let loose = looseTasks
        let isEmpty = lists.isEmpty && loose.isEmpty && habits.isEmpty

        Group {
            if isEmpty {
                ContentUnavailableView("垃圾桶是空的", systemImage: "trash")
            } else {
                List {
                    if !lists.isEmpty {
                        Section("清单") {
                            ForEach(lists) { list in
                                row(
                                    title: list.name,
                                    subtitle: "\((list.tasks ?? []).filter(\.deletedWithList).count) 个任务",
                                    deletedAt: list.deletedAt
                                )
                                .swipeActions(edge: .leading) {
                                    restoreButton { TaskStore.restoreList(list) }
                                }
                                .swipeActions(edge: .trailing) {
                                    purgeButton { TaskStore.purge(list, in: context) }
                                }
                            }
                        }
                    }
                    if !loose.isEmpty {
                        Section("任务") {
                            ForEach(loose) { task in
                                row(title: task.title, subtitle: task.list?.name, deletedAt: task.deletedAt)
                                    .swipeActions(edge: .leading) {
                                        restoreButton { try? TaskStore.restoreTask(task, in: context) }
                                    }
                                    .swipeActions(edge: .trailing) {
                                        purgeButton { TaskStore.purge(task, in: context) }
                                    }
                            }
                        }
                    }
                    if !habits.isEmpty {
                        Section("习惯") {
                            ForEach(habits) { habit in
                                row(
                                    title: habit.name,
                                    subtitle: "\(habit.checkIns?.count ?? 0) 次打卡",
                                    deletedAt: habit.deletedAt
                                )
                                .swipeActions(edge: .leading) {
                                    restoreButton { HabitStore.restore(habit) }
                                }
                                .swipeActions(edge: .trailing) {
                                    purgeButton { context.delete(habit) }
                                }
                            }
                        }
                    }
                    Section {
                    } footer: {
                        Text("垃圾桶里的内容会在 30 天后自动彻底删除。")
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
                .pageBackground()
            }
        }
        .navigationTitle("垃圾桶")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("清空") { isConfirmingEmpty = true }
                    .disabled(isEmpty)
                    .accessibilityIdentifier("emptyTrash")
            }
        }
        .confirmationDialog("清空垃圾桶？", isPresented: $isConfirmingEmpty, titleVisibility: .visible) {
            Button("彻底删除", role: .destructive) {
                withAnimation { try? TaskStore.emptyTrash(in: context) }
            }
        } message: {
            Text("清空后无法恢复。")
        }
    }

    private func row(title: String, subtitle: String?, deletedAt: Date?) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .accessibilityIdentifier("trashRow")
                if let subtitle {
                    Text(subtitle).font(.caption).foregroundStyle(Color.textSecondary)
                }
            }
            Spacer()
            if let deletedAt {
                Text("\(TrashRules.daysLeft(deletedAt: deletedAt, now: now)) 天")
                    .font(.footnote)
                    .foregroundStyle(Color.textSecondary)
                    .accessibilityLabel("\(TrashRules.daysLeft(deletedAt: deletedAt, now: now)) 天后彻底删除")
            }
        }
    }

    private func restoreButton(_ action: @escaping () -> Void) -> some View {
        Button("恢复", systemImage: "arrow.uturn.backward") {
            withAnimation { action() }
        }
        .tint(.accentColor)
    }

    private func purgeButton(_ action: @escaping () -> Void) -> some View {
        Button("彻底删除", systemImage: "trash.slash", role: .destructive) {
            withAnimation { action() }
        }
    }
}
