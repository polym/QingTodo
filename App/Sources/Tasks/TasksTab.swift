import QingCore
import SwiftData
import SwiftUI

/// Status pages reached from the "···" menu; pushed onto the Tasks tab's stack.
enum SystemPage: Hashable, Identifiable {
    case wontDo
    case trash

    var id: Self { self }
}

/// The Tasks tab: task center and Inbox behind a segmented switch, with the system
/// pages and settings in the "···" menu.
struct TasksTab: View {
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.modelContext) private var context
    @Environment(\.taskCenterRequest) private var taskCenterRequest

    @Query(filter: #Predicate<TaskList> { $0.deletedAt == nil }, sort: \TaskList.sortOrder)
    private var lists: [TaskList]
    @Query(filter: #Predicate<TaskItem> { $0.deletedAt == nil })
    private var tasks: [TaskItem]

    /// Cold start always shows the task center.
    @State private var page: TaskPage = .taskCenter
    @State private var systemPage: SystemPage?
    @State private var isSettingsPresented = false
    /// Reference time for Today; refreshed when the app becomes active or the day changes.
    @State private var now = Date.now
    @AppStorage("remindersEnabled") private var remindersEnabled = true

    private var inbox: TaskList? { lists.first { $0.kind == .inbox } }

    var body: some View {
        NavigationStack {
            Group {
                switch page {
                case .taskCenter:
                    TaskCenterView(now: now, inbox: inbox)
                case .inbox:
                    if let inbox {
                        TaskListView(list: inbox)
                    }
                }
            }
            // Not displayed (the segmented switch takes its place) but names the bar.
            .navigationTitle(page == .taskCenter ? "任务中心" : "收集箱")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) { segmentedSwitch }
                ToolbarItem(placement: .topBarTrailing) { moreMenu }
            }
            .navigationDestination(item: $systemPage) { target in
                switch target {
                case .wontDo: WontDoView()
                case .trash: TrashView(now: now)
                }
            }
        }
        .sheet(isPresented: $isSettingsPresented) {
            SettingsView()
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            now = .now
            try? TaskStore.purgeExpired(in: context)
        }
        .onChange(of: taskCenterRequest) {
            systemPage = nil
            page = .taskCenter
        }
        .task { try? TaskStore.purgeExpired(in: context) }
        .task(id: reminderKey) {
            // UI tests skip reminders so the permission alert never blocks them.
            guard !ProcessInfo.processInfo.arguments.contains("-uiTesting") else { return }
            // Syncing an empty set clears pending reminders when they are turned off.
            await ReminderScheduler.sync(remindersEnabled ? tasks : [])
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
            now = .now
        }
    }

    /// Changes whenever anything that affects due-date reminders changes.
    private var reminderKey: [String] {
        tasks.map { task in
            "\(task.id)|\(task.dueDate?.timeIntervalSince1970 ?? -1)|\(task.statusRaw)|\(task.title)"
        } + ["\(Calendar.current.startOfDay(for: now).timeIntervalSince1970)", "\(remindersEnabled)"]
    }

    // MARK: Segmented switch

    /// Task center count: overdue plus today. Inbox count: open undated tasks.
    private var centerCount: Int { TodayQuery.groups(tasks, now: now).count }
    private var inboxCount: Int { InboxQuery.openCount(inbox?.tasks ?? []) }

    private var segmentedSwitch: some View {
        Picker("任务页面", selection: $page) {
            segmentLabel("任务中心", count: centerCount).tag(TaskPage.taskCenter)
            segmentLabel("收集箱", count: inboxCount).tag(TaskPage.inbox)
        }
        .pickerStyle(.segmented)
        .fixedSize()
        .accessibilityIdentifier("tasksSegment")
    }

    private func segmentLabel(_ title: String, count: Int) -> some View {
        Text(count > 0 ? "\(title) \(count)" : title)
            .accessibilityLabel(count > 0 ? "\(title)，\(count) 个未完成" : title)
    }

    // MARK: More menu

    private var moreMenu: some View {
        Menu {
            if page == .inbox, let inbox {
                Picker("排序方式", selection: Binding(get: { inbox.sortMode.inboxEffective }, set: { mode in
                    withAnimation { inbox.sortMode = mode }
                })) {
                    ForEach(TaskSort.inboxOptions, id: \.self) { Text($0.title).tag($0) }
                }
                .pickerStyle(.menu)
                .accessibilityIdentifier("menu.sort")

                Button(
                    inbox.hideCompleted ? "显示已完成" : "隐藏已完成",
                    systemImage: inbox.hideCompleted ? "eye" : "eye.slash"
                ) {
                    withAnimation { inbox.hideCompleted.toggle() }
                }
                .accessibilityIdentifier("menu.toggleCompleted")

                Divider()
            }
            Button("已放弃", systemImage: "xmark.circle") { systemPage = .wontDo }
                .accessibilityIdentifier("menu.wontDo")
            Button("垃圾桶", systemImage: "trash") { systemPage = .trash }
                .accessibilityIdentifier("menu.trash")
            Button("设置", systemImage: "gearshape") { isSettingsPresented = true }
                .accessibilityIdentifier("menu.settings")
        } label: {
            Image(systemName: "ellipsis.circle")
        }
        .accessibilityLabel("更多")
        .accessibilityIdentifier("tasksMore")
    }
}
