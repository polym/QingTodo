import SwiftUI

/// Habit detail. Filled in by slice 13.
struct HabitDetailView: View {
    let habit: Habit

    var body: some View {
        ContentUnavailableView(habit.name, systemImage: "calendar")
            .navigationTitle(habit.name)
            .navigationBarTitleDisplayMode(.inline)
    }
}
