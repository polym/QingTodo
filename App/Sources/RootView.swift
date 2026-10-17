import QingCore
import SwiftUI

struct RootView: View {
    @State private var selection: AppTab = .initial

    var body: some View {
        TabView(selection: $selection) {
            ForEach(AppTab.allCases, id: \.self) { tab in
                content(for: tab)
                    .tabItem { Label(tab.title, systemImage: tab.systemImage) }
                    .tag(tab)
            }
        }
    }

    @ViewBuilder
    private func content(for tab: AppTab) -> some View {
        switch tab {
        case .tasks: TasksTab()
        case .calendar: CalendarTab()
        case .focus: FocusTab()
        case .habits: HabitsTab()
        default: PlaceholderView(title: tab.title)
        }
    }
}

/// Temporary content until each module's slice is implemented.
private struct PlaceholderView: View {
    let title: String

    var body: some View {
        NavigationStack {
            ContentUnavailableView(title, systemImage: "hammer")
                .navigationTitle(title)
        }
    }
}

extension AppTab {
    var title: String {
        switch self {
        case .tasks: "任务"
        case .calendar: "日历"
        case .focus: "专注"
        case .habits: "习惯"
        case .more: "更多"
        }
    }

    var systemImage: String {
        switch self {
        case .tasks: "checkmark.square"
        case .calendar: "calendar"
        case .focus: "timer"
        case .habits: "circle.dashed"
        case .more: "ellipsis"
        }
    }
}

#Preview {
    RootView()
        .modelContainer(for: TaskStore.modelTypes, inMemory: true)
}
