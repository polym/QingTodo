import AppIntents

/// Siri and Shortcuts phrases for opening the Ideas composer.
struct IdeasShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: OpenIdeasIntent(),
            phrases: [
                "用\(.applicationName)记一条闪念",
                "\(.applicationName)闪念",
            ],
            shortTitle: "记一条闪念",
            systemImageName: "lightbulb"
        )
    }
}
