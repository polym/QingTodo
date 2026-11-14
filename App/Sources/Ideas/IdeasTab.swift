import SwiftUI

/// Placeholder for the planned Ideas module; it has no actions yet.
struct IdeasTab: View {
    var body: some View {
        NavigationStack {
            ContentUnavailableView(
                "闪念即将推出",
                systemImage: "lightbulb",
                description: Text("随手记下一闪而过的想法")
            )
            .accessibilityIdentifier("ideasPlaceholder")
            .navigationTitle("闪念")
        }
    }
}
