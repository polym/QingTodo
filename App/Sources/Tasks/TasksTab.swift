import QingCore
import SwiftData
import SwiftUI

/// The Tasks tab: the selected list plus the navigation drawer.
struct TasksTab: View {
    @Query(filter: #Predicate<TaskList> { $0.deletedAt == nil }, sort: \TaskList.sortOrder)
    private var lists: [TaskList]

    @State private var selectedID: UUID?
    @State private var isDrawerOpen = false

    private var inbox: TaskList? { lists.first { $0.kind == .inbox } }
    private var userLists: [TaskList] { lists.filter { $0.kind == .user } }
    /// Falls back to the Inbox when nothing is selected or the selected list was deleted.
    private var selected: TaskList? { lists.first { $0.id == selectedID } ?? inbox }

    var body: some View {
        ZStack(alignment: .leading) {
            NavigationStack {
                if let list = selected {
                    TaskListView(list: list)
                        .id(list.id)
                        .toolbar {
                            ToolbarItem(placement: .topBarLeading) {
                                Button { setDrawer(open: true) } label: {
                                    Image(systemName: "line.3.horizontal")
                                }
                                .accessibilityLabel("打开清单导航")
                                .accessibilityIdentifier("openDrawer")
                            }
                        }
                } else {
                    ProgressView()
                }
            }
            .overlay(alignment: .leading) { edgeSwipeArea }

            Drawer(
                isOpen: isDrawerOpen,
                inbox: inbox,
                userLists: userLists,
                selectedID: selected?.id,
                onSelect: { list in
                    selectedID = list.id
                    setDrawer(open: false)
                },
                onClose: { setDrawer(open: false) }
            )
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
