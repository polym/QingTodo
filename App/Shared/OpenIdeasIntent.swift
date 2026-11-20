import AppIntents

/// Opens the Ideas tab ready to type. Compiled into the app and the control extension, so
/// the lock screen control can run it and the app performs it.
struct OpenIdeasIntent: AppIntent {
    static let title: LocalizedStringResource = "记一条闪念"
    static let description = IntentDescription("打开闪念，直接开始输入。")
    static let openAppWhenRun = true

    @MainActor
    func perform() async throws -> some IntentResult {
        LaunchRoute.shared.pending = .ideasComposer
        return .result()
    }
}
