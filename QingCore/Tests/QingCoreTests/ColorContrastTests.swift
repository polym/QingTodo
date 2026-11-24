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
        for bg in [L.card, L.goalPage] {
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

    /// Calendar heat (unify DESIGN.md): day numbers meet AA on every level, light and dark.
    @Test func heatNumbersMeetAA() {
        #expect(L.heat == [0xE0F2A6, 0xB2DC4E, 0x80A532, 0x18201A])
        #expect(D.heat == [0x262B1E, 0x3A4A22, 0x56702A, 0xC8F169])
        for (index, fill) in L.heat.enumerated() {
            #expect(ColorContrast.ratio(L.heatInk(level: index), fill) >= ColorContrast.textAA)
        }
        for (index, fill) in D.heat.enumerated() {
            #expect(ColorContrast.ratio(D.heatInk(level: index), fill) >= ColorContrast.textAA)
        }
        // The top level is reversed: lime digits on ink in light, ink digits on lime in dark.
        #expect(L.heatInk(level: 3) == L.goalLime)
        #expect(D.heatInk(level: 3) == L.goalInk)
        #expect(L.heatInk(level: 0) == L.goalInk)
        #expect(D.heatInk(level: 0) == D.goalInk)
    }

    /// Light levels are told apart by lightness: card, then each level, at least 1.2 apart.
    @Test func lightHeatLevelsAreDistinct() {
        let steps = [L.card] + L.heat
        for (a, b) in zip(steps, steps.dropFirst()) {
            #expect(ColorContrast.ratio(a, b) >= 1.2)
        }
    }

    /// The selection ring is ink on the calendar card.
    @Test func selectionRingMeetsGraphicAA() {
        #expect(ColorContrast.ratio(L.goalInk, L.card) >= ColorContrast.graphicAA)
        #expect(ColorContrast.ratio(D.goalInk, D.card) >= ColorContrast.graphicAA)
    }

    /// Progress ring fill on the overview block: lime on ink in light, ink on the light block in dark.
    @Test func progressRingMeetsGraphicAA() {
        #expect(ColorContrast.ratio(L.goalLime, L.goalInk) >= ColorContrast.graphicAA)
        #expect(ColorContrast.ratio(L.goalInk, D.goalInk) >= ColorContrast.graphicAA)
    }
}
