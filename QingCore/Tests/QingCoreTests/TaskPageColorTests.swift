import Testing
@testable import QingCore

/// Contrast table of the task page DESIGN.md (Colors section), light and dark.
struct TaskPageColorTests {
    typealias L = ColorTokens.Light
    typealias D = ColorTokens.Dark

    func text(_ fg: UInt32, _ bg: UInt32) -> Bool { ColorContrast.ratio(fg, bg) >= ColorContrast.textAA }
    func graphic(_ fg: UInt32, _ bg: UInt32) -> Bool { ColorContrast.ratio(fg, bg) >= ColorContrast.graphicAA }

    /// Only the high tag is filled; medium and low are gray outline and text.
    @Test func priorityTagTextMeetsAA() {
        #expect(text(L.onPriority, L.priorityHigh))
        #expect(text(D.onPriority, D.priorityHigh))
        #expect(text(L.priorityMedium, L.card))
        #expect(text(D.priorityMedium, D.card))
    }

    @Test func priorityStrokesMeetGraphicAAOnCards() {
        for color in L.priorityTags {
            #expect(graphic(color, L.card))
        }
        #expect(graphic(L.priorityNone, L.card))
        for color in D.priorityTags {
            #expect(graphic(color, D.card))
        }
        #expect(graphic(D.priorityNone, D.card))
    }

    @Test func doneTitleBadgesAndChipsMeetAA() {
        // Unify DESIGN.md: done title on the white card, badges, goal and overdue tags.
        #expect(text(L.textDone, L.card))
        #expect(text(D.textDone, D.card))
        #expect(text(L.goalInkSecondary, L.surfaceChip))
        #expect(text(D.goalInkSecondary, D.surfaceChip))
        #expect(text(L.goalInk, L.goalLime))
        #expect(text(L.goalPage, L.goalInk))
        #expect(text(D.goalPage, D.goalInk))
        #expect(text(L.textSecondary, L.surfaceChip))
        #expect(text(D.textSecondary, D.surfaceChip))
        #expect(text(L.brand, L.badgeGoalFill))
        #expect(text(D.brand, D.badgeGoalFill))
        #expect(text(L.textPrimary, L.surfaceChip))
        #expect(text(D.textPrimary, D.surfaceChip))
        #expect(text(0xFFFFFF, L.brand))
        #expect(text(D.page, D.brand))
        #expect(text(L.textSecondary, L.surfaceNote))
        #expect(text(D.textSecondary, D.surfaceNote))
    }

    @Test func specPriorityEstimatesFailForTagText() {
        // Documents why the first prototype colors were darkened.
        for old: UInt32 in [0xE5534B, 0xC9771F, 0x3B7DDD] {
            #expect(!text(0xFFFFFF, old))
        }
    }
}
