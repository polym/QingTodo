import QingCore
import SwiftUI
import UIKit

struct RootView: View {
    @State private var selection: AppTab = .initial
    @State private var taskCenterRequest = 0
    @State private var ideasComposerRequest = IdeasComposerRequest()
    @State private var editPanel = EditPanelPresenter()
    @State private var launchRoute = LaunchRoute.shared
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
            // A routed switch sends its own request with the intent source.
            guard tab == .ideas, launchRoute.pending == nil else { return }
            ideasComposerRequest = IdeasComposerRequest(count: ideasComposerRequest.count + 1, source: .tabBar)
        }
        // `.task(id:)` also covers a request left by an intent before this view existed.
        .task(id: launchRoute.pending) {
            guard launchRoute.pending == .ideasComposer else { return }
            await openIdeasComposer()
            launchRoute.pending = nil
        }
        .environment(\.openTaskCenter, OpenTaskCenterAction {
            selection = .tasks
            taskCenterRequest += 1
        })
        .preferredColorScheme(AppearanceMode(storedValue: appearance).colorScheme)
    }

    /// Lock screen control, Siri, Shortcuts: close whatever is on top (the task edit panel,
    /// any sheet or full-screen cover, which keep their own close rules), then show Ideas
    /// with the keyboard up.
    private func openIdeasComposer() async {
        if editPanel.isOpen { editPanel.close(showingHint: false) }
        let root = UIApplication.shared.connectedScenes
            .compactMap { ($0 as? UIWindowScene)?.keyWindow }
            .first?.rootViewController
        if let root, root.presentedViewController != nil {
            await withCheckedContinuation { done in root.dismiss(animated: true) { done.resume() } }
        }
        selection = .ideas
        ideasComposerRequest = IdeasComposerRequest(count: ideasComposerRequest.count + 1, source: .intent)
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
