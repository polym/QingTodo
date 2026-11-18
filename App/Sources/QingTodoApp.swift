import SwiftData
import SwiftUI

@main
struct QingTodoApp: App {
    let container: ModelContainer

    init() {
        do {
            // UI tests launch with a clean in-memory store.
            let inMemory = ProcessInfo.processInfo.arguments.contains("-uiTesting")
            if inMemory {
                // Collapse state kept in UserDefaults would leak between UI tests.
                for key in ["taskCenterCompletedCollapsed", "goalsCompletedCollapsed"] {
                    UserDefaults.standard.removeObject(forKey: key)
                }
            }
            container = try TaskStore.makeContainer(inMemory: inMemory)
            try TaskStore.ensureInbox(in: container.mainContext)
            try TaskStore.migrateLegacyData(in: container.mainContext)
        } catch {
            fatalError("Failed to open data store: \(error)")
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
        }
        .modelContainer(container)
    }
}
