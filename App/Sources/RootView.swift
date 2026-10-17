import QingCore
import SwiftUI

struct RootView: View {
    @State private var selection: AppTab = .initial
    @AppStorage("appearance") private var appearance = AppearanceMode.system.rawValue

    var body: some View {
        TabView(selection: $selection) {
            ForEach(AppTab.allCases, id: \.self) { tab in
                content(for: tab)
                    .tabItem { Label(tab.title, systemImage: tab.systemImage) }
                    .tag(tab)
            }
        }
        .preferredColorScheme(AppearanceMode(storedValue: appearance).colorScheme)
    }

    @ViewBuilder
    private func content(for tab: AppTab) -> some View {
        switch tab {
        case .tasks: TasksTab()
        case .calendar: CalendarTab()
        case .focus: FocusTab()
        case .habits: HabitsTab()
        case .more: SettingsView()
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
