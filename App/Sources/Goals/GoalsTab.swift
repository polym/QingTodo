import SwiftUI

/// The Goals tab. Filled in by the goal slices; for now it shows an empty state.
struct GoalsTab: View {
    var body: some View {
        NavigationStack {
            ContentUnavailableView(
                "还没有目标",
                systemImage: "target",
                description: Text("轻点 + 新建一个目标")
            )
            .accessibilityIdentifier("goalsEmpty")
            .navigationTitle("目标进度")
        }
    }
}
