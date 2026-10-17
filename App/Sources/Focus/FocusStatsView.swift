import SwiftUI

/// Focus statistics. Filled in by slice 11.
struct FocusStatsView: View {
    var body: some View {
        ContentUnavailableView("专注统计", systemImage: "chart.bar")
            .navigationTitle("专注统计")
            .navigationBarTitleDisplayMode(.inline)
    }
}
