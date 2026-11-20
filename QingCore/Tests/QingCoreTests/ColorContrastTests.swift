import Testing
@testable import QingCore

struct ColorContrastTests {
    typealias L = ColorTokens.Light
    typealias D = ColorTokens.Dark

    /// Goals tab: a finished goal's gray bar fill on the brand-tint track (graphic AA).
    @Test func finishedGoalBarStandsOutOnItsTrack() {
        #expect(ColorContrast.ratio(L.textDone, L.brandTint) >= ColorContrast.graphicAA)
        #expect(ColorContrast.ratio(D.textDone, D.brandTint) >= ColorContrast.graphicAA)
    }

    /// Goal detail: the 7-day chart's bars on the card (graphic AA).
    @Test func weekChartBarsStandOutOnTheCard() {
        #expect(ColorContrast.ratio(L.brandCheck, L.card) >= ColorContrast.graphicAA)
        #expect(ColorContrast.ratio(D.brandCheck, D.card) >= ColorContrast.graphicAA)
    }

    /// Goals tab (bento): text on every goal color, the +N button and the lime label.
    @Test func goalTileTextMeetsAAOnEveryGoalColor() {
        #expect(L.goalColors.count == GoalColor.allCases.count)
        #expect(D.goalColors.count == GoalColor.allCases.count)
        for bg in L.goalColors {
            #expect(ColorContrast.ratio(L.goalInk, bg) >= ColorContrast.textAA)
            #expect(ColorContrast.ratio(L.goalInkSecondary, bg) >= ColorContrast.textAA)
        }
        for bg in D.goalColors {
            #expect(ColorContrast.ratio(D.goalInk, bg) >= ColorContrast.textAA)
            #expect(ColorContrast.ratio(D.goalInkSecondary, bg) >= ColorContrast.textAA)
        }
        #expect(ColorContrast.ratio(0xFFFFFF, L.goalInk) >= ColorContrast.textAA)
        #expect(ColorContrast.ratio(L.goalInk, L.goalLime) >= ColorContrast.textAA)
        #expect(ColorContrast.ratio(L.goalInk, D.goalLime) >= ColorContrast.textAA)
        // The week block: page-colored text on ink.
        #expect(ColorContrast.ratio(L.goalPage, L.goalInk) >= ColorContrast.textAA)
        #expect(ColorContrast.ratio(D.goalPage, D.goalInk) >= ColorContrast.textAA)
    }

    @Test func convertButtonCaptionMeetsAAOnTheActionFill() {
        #expect(ColorContrast.ratio(L.actionCaption, L.goalInk) >= ColorContrast.textAA)
        #expect(ColorContrast.ratio(D.actionCaption, D.goalLime) >= ColorContrast.textAA)
    }

    @Test func ideaDeleteTextMeetsAAOnChipAndCard() {
        for bg in [L.surfaceChip, L.card] { #expect(ColorContrast.ratio(L.destructiveText, bg) >= ColorContrast.textAA) }
        for bg in [D.surfaceChip, D.card] { #expect(ColorContrast.ratio(D.destructiveText, bg) >= ColorContrast.textAA) }
    }

    @Test func knownRatios() {
        #expect(abs(ColorContrast.ratio(0x000000, 0xFFFFFF) - 21) < 0.01)
        #expect(ColorContrast.ratio(0x777777, 0x777777) == 1)
    }

    @Test func specBrandGreenFailsOnWhite() {
        // Documents why the spec value is not used as-is.
        #expect(ColorContrast.ratio(0x8BAF7C, 0xFFFFFF) < ColorContrast.graphicAA)
    }

    @Test func lightTextMeetsAA() {
        for bg in [L.card, L.pageTop, L.pageBottom] {
            #expect(ColorContrast.ratio(L.textPrimary, bg) >= ColorContrast.textAA)
            #expect(ColorContrast.ratio(L.textSecondary, bg) >= ColorContrast.textAA)
            #expect(ColorContrast.ratio(L.brand, bg) >= ColorContrast.textAA)
        }
        #expect(ColorContrast.ratio(L.textPrimary, L.brandTint) >= ColorContrast.textAA)
    }

    @Test func whiteIconOnBrandMeetsGraphicAA() {
        #expect(ColorContrast.ratio(0xFFFFFF, L.brand) >= ColorContrast.graphicAA)
    }

    @Test func darkTextMeetsAA() {
        for bg in [D.page, D.card] {
            #expect(ColorContrast.ratio(D.textPrimary, bg) >= ColorContrast.textAA)
            #expect(ColorContrast.ratio(D.textSecondary, bg) >= ColorContrast.textAA)
            #expect(ColorContrast.ratio(D.brand, bg) >= ColorContrast.textAA)
        }
        #expect(ColorContrast.ratio(D.textPrimary, D.brandTint) >= ColorContrast.textAA)
    }

    @Test func darkIconOnBrandMeetsGraphicAA() {
        // In dark mode the FAB glyph is dark on the light green brand.
        #expect(ColorContrast.ratio(D.page, D.brand) >= ColorContrast.graphicAA)
    }

    @Test func overdueBadgeTextMeetsAA() {
        #expect(ColorContrast.ratio(L.overdueBadgeText, L.overdueBadgeFill) >= ColorContrast.textAA)
        #expect(ColorContrast.ratio(D.overdueBadgeText, D.overdueBadgeFill) >= ColorContrast.textAA)
    }

    @Test func heatNumbersMeetAA() {
        for fill in L.heat + [L.heatEmptySelected] {
            #expect(ColorContrast.ratio(L.textPrimary, fill) >= ColorContrast.textAA)
        }
        for (index, fill) in D.heat.enumerated() {
            #expect(ColorContrast.ratio(D.heatInk(level: index), fill) >= ColorContrast.textAA)
        }
        #expect(ColorContrast.ratio(D.textPrimary, D.heatEmptySelected) >= ColorContrast.textAA)
    }

    @Test func todayTagTextMeetsAA() {
        #expect(ColorContrast.ratio(L.brand, L.brandTint) < ColorContrast.textAA)
        #expect(ColorContrast.ratio(L.brandDeep, L.brandTint) >= ColorContrast.textAA)
        #expect(ColorContrast.ratio(D.brand, D.brandTint) >= ColorContrast.textAA)
    }

    @Test func selectionRingMeetsGraphicAA() {
        // The selection ring is drawn in the brand color on the page background.
        #expect(ColorContrast.ratio(L.brand, L.pageBottom) >= ColorContrast.graphicAA)
        #expect(ColorContrast.ratio(D.brand, D.page) >= ColorContrast.graphicAA)
    }
}
