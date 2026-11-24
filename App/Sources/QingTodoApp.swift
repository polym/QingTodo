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
                for key in ["taskCenterCompletedCollapsed", "focusTimerState", "focusTarget"] {
                    UserDefaults.standard.removeObject(forKey: key)
                }
            }
            container = try TaskStore.makeContainer(inMemory: inMemory)
            try TaskStore.ensureInbox(in: container.mainContext)
            try TaskStore.migrateLegacyData(in: container.mainContext)
        } catch {
            fatalError("Failed to open data store: \(error)")
        }
        // Set before any view exists: a lock screen button can launch the app in the background.
        let focus = FocusController.shared
        focus.container = container
        focus.refreshTotals()
        FocusIntentBridge.perform = { action in
            switch action {
            case .pause: focus.pause()
            case .resume: focus.start()
            case .abandon: focus.abandon()
            case .skipBreak: focus.skipBreak()
            }
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
        }
        .modelContainer(container)
    }
}
