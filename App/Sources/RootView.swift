import QingCore
import SwiftUI

struct RootView: View {
    @State private var selection: AppTab = .initial
    @State private var taskCenterRequest = 0
    @State private var ideasComposerRequest = IdeasComposerRequest()
    @State private var editPanel = EditPanelPresenter()
    @AppStorage("appearance") private var appearance = AppearanceMode.system.rawValue

    var body: some View {
        TabView(selection: $selection) {
            ForEach(AppTab.allCases, id: \.self) { tab in
                content(for: tab)
                    .tabItem { Label(tab.title, systemImage: tab.systemImage) }
                    .tag(tab)
            }
        }
        // Above the tab bar so the edit panel covers the whole screen.
        .overlay { EditPanelOverlay() }
        .environment(editPanel)
        .environment(\.taskCenterRequest, taskCenterRequest)
        .environment(\.ideasComposerRequest, ideasComposerRequest)
        .onChange(of: selection) { _, tab in
            guard tab == .ideas else { return }
            ideasComposerRequest = IdeasComposerRequest(count: ideasComposerRequest.count + 1, source: .tabBar)
        }
        .environment(\.openTaskCenter, OpenTaskCenterAction {
            selection = .tasks
            taskCenterRequest += 1
        })
        .preferredColorScheme(AppearanceMode(storedValue: appearance).colorScheme)
    }

    @ViewBuilder
    private func content(for tab: AppTab) -> some View {
        switch tab {
        case .calendar: CalendarTab()
        case .tasks: TasksTab()
        case .goals: GoalsTab()
        case .ideas: IdeasTab()
        }
    }
}

extension AppTab {
    var title: String {
        switch self {
        case .calendar: "日历"
        case .tasks: "任务"
        case .goals: "目标进度"
        case .ideas: "闪念"
        }
    }

    var systemImage: String {
        switch self {
        case .calendar: "calendar"
        case .tasks: "checkmark.square"
        case .goals: "target"
        case .ideas: "lightbulb"
        }
    }
}

#Preview {
    RootView()
        .modelContainer(for: TaskStore.modelTypes, inMemory: true)
}
