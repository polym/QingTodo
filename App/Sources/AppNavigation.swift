import SwiftUI

/// Switches to the Tasks tab and shows the task center. Set by RootView.
struct OpenTaskCenterAction {
    var action: @MainActor () -> Void = {}

    @MainActor
    func callAsFunction() { action() }
}

private struct OpenTaskCenterKey: EnvironmentKey {
    static let defaultValue = OpenTaskCenterAction()
}

/// Bumped each time another tab asks the Tasks tab to show its task center.
private struct TaskCenterRequestKey: EnvironmentKey {
    static let defaultValue = 0
}

extension EnvironmentValues {
    var openTaskCenter: OpenTaskCenterAction {
        get { self[OpenTaskCenterKey.self] }
        set { self[OpenTaskCenterKey.self] = newValue }
    }

    var taskCenterRequest: Int {
        get { self[TaskCenterRequestKey.self] }
        set { self[TaskCenterRequestKey.self] = newValue }
    }
}
