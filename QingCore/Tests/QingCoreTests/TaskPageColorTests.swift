import Testing
@testable import QingCore

/// Contrast table of the task page DESIGN.md (Colors section), light and dark.
struct TaskPageColorTests {
    typealias L = ColorTokens.Light
    typealias D = ColorTokens.Dark

    func text(_ fg: UInt32, _ bg: UInt32) -> Bool { ColorContrast.ratio(fg, bg) >= ColorContrast.textAA }
    func graphic(_ fg: UInt32, _ bg: UInt32) -> Bool { ColorContrast.ratio(fg, bg) >= ColorContrast.graphicAA }

    @Test func priorityTagTextMeetsAA() {
        for p in L.priorityTags { #expect(text(L.onPriority, p)) }
        for p in D.priorityTags { #expect(text(D.onPriority, p)) }
    }

    @Test func priorityStrokesMeetGraphicAAOnCardsAndTints() {
        for (color, tint) in zip(L.priorityTags, L.priorityTints) {
            #expect(graphic(color, L.card))
            #expect(graphic(color, tint))
            #expect(graphic(color, L.pageTop))
        }
        #expect(graphic(L.priorityNone, L.card))
        for (color, tint) in zip(D.priorityTags, D.priorityTints) {
            #expect(graphic(color, D.card))
            #expect(graphic(color, tint))
        }
        #expect(graphic(D.priorityNone, D.card))
    }

    @Test func whiteTextMeetsAAOnBothEndsOfHeroGradients() {
        for end in L.heroCenter + L.heroInbox { #expect(text(0xFFFFFF, end)) }
        for end in D.heroCenter + D.heroInbox { #expect(text(0xFFFFFF, end)) }
    }

    @Test func doneTitleBadgesAndChipsMeetAA() {
        #expect(text(L.textDone, L.cardDone))
        #expect(text(D.textDone, D.cardDone))
        #expect(text(L.badgeText, L.badgeFill))
        #expect(text(D.badgeText, D.badgeFill))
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
