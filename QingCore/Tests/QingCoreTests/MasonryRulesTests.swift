import Testing
@testable import QingCore

struct MasonryRulesTests {
    @Test func eachItemGoesToTheShorterColumnLeftOnTies() {
        let p = MasonryRules.place(heights: [100, 40, 30, 50], columns: 2, spacing: 10)
        #expect(p.items.map(\.column) == [0, 1, 1, 1])
        #expect(p.items.map(\.y) == [0, 0, 50, 90])
        #expect(p.height == 140)
    }

    @Test func oneColumnStacksInOrder() {
        let p = MasonryRules.place(heights: [20, 30], columns: 1, spacing: 10)
        #expect(p.items.map(\.column) == [0, 0])
        #expect(p.items.map(\.y) == [0, 30])
        #expect(p.height == 60)
    }

    @Test func emptyWallHasNoHeight() {
        let p = MasonryRules.place(heights: [], columns: 2, spacing: 10)
        #expect(p.items.isEmpty)
        #expect(p.height == 0)
    }
}
