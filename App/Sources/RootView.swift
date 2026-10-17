import QingCore
import SwiftUI

struct RootView: View {
    @State private var selection: AppTab = .initial

    var body: some View {
        TabView(selection: $selection) {
            ForEach(AppTab.allCases, id: \.self) { tab in
                PlaceholderView(title: tab.title)
                    .tabItem { Label(tab.title, systemImage: tab.systemImage) }
                    .tag(tab)
            }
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
}
