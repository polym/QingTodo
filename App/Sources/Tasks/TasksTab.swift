import QingCore
import SwiftData
import SwiftUI

/// What the Tasks tab is showing.
enum TasksSelection: Hashable {
    case today
    case wontDo
    case trash
    case list(UUID)
}

/// The Tasks tab: the selected list or smart list plus the navigation drawer.
struct TasksTab: View {
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.modelContext) private var context
    @Environment(\.taskCenterRequest) private var taskCenterRequest

    @Query(filter: #Predicate<TaskList> { $0.deletedAt == nil }, sort: \TaskList.sortOrder)
    private var lists: [TaskList]
    @Query(filter: #Predicate<TaskItem> { $0.deletedAt == nil })
    private var tasks: [TaskItem]

    /// Starts on the task center; nil (e.g. a deleted list) falls back to the Inbox.
    @State private var selection: TasksSelection? = .today
    @State private var isDrawerOpen = false
    /// Reference time for Today; refreshed when the app becomes active or the day changes.
    @State private var now = Date.now
    @AppStorage("remindersEnabled") private var remindersEnabled = true

    private var inbox: TaskList? { lists.first { $0.kind == .inbox } }
    private var userLists: [TaskList] { lists.filter { $0.kind == .user } }

    /// The list being shown, falling back to the Inbox when nothing is selected
    /// or the selected list was deleted. Nil while Today is shown.
    private var selectedList: TaskList? {
        switch selection {
        case .today, .wontDo, .trash: nil
        case .list(let id): lists.first { $0.id == id } ?? inbox
        case nil: inbox
        }
    }

    var body: some View {
        ZStack(alignment: .leading) {
            NavigationStack {
                content
                    .toolbar {
                        ToolbarItem(placement: .topBarLeading) {
                            Button { setDrawer(open: true) } label: {
                                Image(systemName: "line.3.horizontal")
                            }
                            .accessibilityLabel("打开清单导航")
                            .accessibilityIdentifier("openDrawer")
                        }
                    }
            }
            .overlay(alignment: .leading) { edgeSwipeArea }

            Drawer(
                isOpen: isDrawerOpen,
                inbox: inbox,
                userLists: userLists,
                selectedID: selectedList?.id,
                now: now,
                todayCount: TodayQuery.groups(tasks, now: now).count,
                selection: selection,
                onSelectSmart: { target in
                    selection = target
                    setDrawer(open: false)
                },
                onSelect: { list in
                    selection = .list(list.id)
                    setDrawer(open: false)
                },
                onClose: { setDrawer(open: false) }
            )
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            now = .now
            try? TaskStore.purgeExpired(in: context)
        }
        .onChange(of: taskCenterRequest) {
            selection = .today
            setDrawer(open: false)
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

    @ViewBuilder
    private var content: some View {
        if selection == .today {
            TaskCenterView(now: now, inbox: inbox)
        } else if selection == .wontDo {
            WontDoView()
        } else if selection == .trash {
            TrashView(now: now)
        } else if let list = selectedList {
            TaskListView(list: list)
                .id(list.id)
        } else {
            ProgressView()
        }
    }

    /// A thin leading strip that opens the drawer with a rightward swipe.
    private var edgeSwipeArea: some View {
        Color.clear
            .frame(width: 16)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 20).onEnded { value in
                    if value.translation.width > 60 { setDrawer(open: true) }
                }
            )
            .accessibilityHidden(true)
    }

    private func setDrawer(open: Bool) {
        withAnimation(.easeOut(duration: 0.25)) { isDrawerOpen = open }
    }
}
