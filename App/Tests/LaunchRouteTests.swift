import Testing
@testable import QingTodo

@MainActor
struct LaunchRouteTests {
    @Test func openIdeasIntentLeavesARequestForRootView() async throws {
        LaunchRoute.shared.pending = nil
        _ = try await OpenIdeasIntent().perform()
        #expect(LaunchRoute.shared.pending == .ideasComposer)
        LaunchRoute.shared.pending = nil
    }
}
