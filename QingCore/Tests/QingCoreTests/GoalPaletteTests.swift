import Testing
@testable import QingCore

struct GoalPaletteTests {
    @Test func colorsComeInAFixedOrderWithChineseNames() {
        #expect(GoalColor.allCases.map(\.rawValue) == ["mint", "peach", "lavender", "sky", "lemon", "rose"])
        #expect(GoalColor.allCases.map(\.name) == ["薄荷", "蜜桃", "薰衣草", "天蓝", "柠檬", "玫瑰"])
    }

    @Test func newGoalsRotateThroughThePalette() {
        #expect(GoalPalette.defaultColor(existingGoalCount: 0) == .mint)
        #expect(GoalPalette.defaultColor(existingGoalCount: 5) == .rose)
        #expect(GoalPalette.defaultColor(existingGoalCount: 7) == .peach)
    }

    @Test func storedColorWinsOtherwiseCreationOrderPicksOne() {
        #expect(GoalPalette.displayColor(stored: "sky", creationIndex: 0) == .sky)
        // Older goals have no color: show one by creation order, without writing it back.
        #expect(GoalPalette.displayColor(stored: nil, creationIndex: 7) == .peach)
        #expect(GoalPalette.displayColor(stored: "unknown", creationIndex: 2) == .lavender)
    }

    @Test func eighteenDistinctIconsAndBlankMeansNone() {
        #expect(GoalPalette.icons.count == 18)
        #expect(Set(GoalPalette.icons).count == 18)
        #expect(GoalPalette.icon(from: " 📚 ") == "📚")
        #expect(GoalPalette.icon(from: "") == nil)
        #expect(GoalPalette.icon(from: nil) == nil)
    }
}
