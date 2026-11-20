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

/// Asks the Ideas tab to focus its composer. Sent by RootView when the user switches to the
/// tab (and, later, by the lock screen control and Siri). Opening or closing sheets never
/// sends one, so the keyboard does not come back by itself.
struct IdeasComposerRequest: Equatable {
    enum Source { case tabBar, intent }
    var count = 0
    var source: Source = .tabBar
}

private struct IdeasComposerRequestKey: EnvironmentKey {
    static let defaultValue = IdeasComposerRequest()
}

extension EnvironmentValues {
    var ideasComposerRequest: IdeasComposerRequest {
        get { self[IdeasComposerRequestKey.self] }
        set { self[IdeasComposerRequestKey.self] = newValue }
    }

    var openTaskCenter: OpenTaskCenterAction {
        get { self[OpenTaskCenterKey.self] }
        set { self[OpenTaskCenterKey.self] = newValue }
    }

    var taskCenterRequest: Int {
        get { self[TaskCenterRequestKey.self] }
        set { self[TaskCenterRequestKey.self] = newValue }
    }
}
