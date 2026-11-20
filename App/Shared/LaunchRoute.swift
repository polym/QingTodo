import Observation

/// A request to open a place in the app from outside the view tree: the lock screen
/// control, Siri and Shortcuts. App Intents run before or beside the UI, so the request
/// waits here until RootView takes it; a cold launch does not lose it.
@MainActor
@Observable
final class LaunchRoute {
    enum Request: Equatable {
        /// The Ideas tab with its composer focused and the keyboard up.
        case ideasComposer
    }

    static let shared = LaunchRoute()

    var pending: Request?
}
