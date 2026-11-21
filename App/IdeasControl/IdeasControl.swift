import AppIntents
import SwiftUI
import WidgetKit

@main
struct IdeasControlBundle: WidgetBundle {
    var body: some Widget {
        IdeasControl()
        FocusLiveActivity()
    }
}

/// The "闪念" button for the lock screen and Control Center (ideas DESIGN.md, Components).
struct IdeasControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "io.github.polym.qingtodo.ideas") {
            ControlWidgetButton(action: OpenIdeasIntent()) {
                Label("闪念", systemImage: "lightbulb")
                    .controlWidgetActionHint("记一条闪念")
            }
        }
        .displayName("闪念")
        .description("记一条闪念")
    }
}
