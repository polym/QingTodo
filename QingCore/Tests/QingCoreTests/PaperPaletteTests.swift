import Testing
@testable import QingCore

/// Contrast table of the paper palette DESIGN.md (ux-QingTodo-palette-2026-11-24).
struct PaperPaletteTests {
    typealias L = ColorTokens.Light
    typealias D = ColorTokens.Dark

    func ratio(_ a: UInt32, _ b: UInt32) -> Double { ColorContrast.ratio(a, b) }

    @Test func paletteValues() {
        #expect(L.goalPage == 0xF6F1EA && L.card == 0xFFFDF9 && L.goalInk == 0x2A2420)
        #expect(L.accent == 0xF25A2C && L.accentText == 0xB83A15 && L.onAccent == 0x2A2420)
        #expect(D.goalPage == 0x1C1815 && D.card == 0x2A2420 && D.accent == 0xFF8A5C)
    }

    @Test func textMeetsAA() {
        for (fg, bg) in [(L.goalInk, L.card), (L.goalInkSecondary, L.card), (L.goalInkSecondary, L.goalPage),
                         (L.goalInkSecondary, L.surfaceChip), (L.textDone, L.card), (L.textSecondary, L.surfaceChip),
                         (D.goalInk, D.card), (D.goalInkSecondary, D.card), (D.goalInkSecondary, D.goalPage),
                         (D.goalInkSecondary, D.surfaceChip), (D.textDone, D.card)] {
            #expect(ratio(fg, bg) >= ColorContrast.textAA)
        }
    }

    /// Buttons carry ink text on orange: white on the accent is only 2.85.
    @Test func buttonTextMeetsAAOnBothEndsOfTheGradient() {
        #expect(ratio(L.onAccent, L.accent) >= ColorContrast.textAA)
        #expect(ratio(L.onAccent, L.accentTop) >= ColorContrast.textAA)
        #expect(ratio(D.onAccent, D.accent) >= ColorContrast.textAA)
        #expect(ratio(D.onAccent, D.accentTop) >= ColorContrast.textAA)
        #expect(ratio(0xFFFFFF, L.accentTop) < ColorContrast.textAA)
    }

    @Test func orangeTextAndTagsMeetAA() {
        for bg in [L.card, L.goalPage, L.accentSoft] { #expect(ratio(L.accentText, bg) >= ColorContrast.textAA) }
        for bg in [D.card, D.goalPage, D.accentSoft] { #expect(ratio(D.accentText, bg) >= ColorContrast.textAA) }
    }

    @Test func accentGraphicsMeetGraphicAAOnCards() {
        #expect(ratio(L.accent, L.card) >= ColorContrast.graphicAA)
        #expect(ratio(D.accent, D.card) >= ColorContrast.graphicAA)
        #expect(ratio(D.accent, D.barTrack) >= ColorContrast.graphicAA)
    }

    @Test func heatNumbersMeetAAAndLevelsStepUp() {
        for (i, fill) in L.heat.enumerated() { #expect(ratio(L.heatInk(level: i), fill) >= ColorContrast.textAA) }
        for (i, fill) in D.heat.enumerated() { #expect(ratio(D.heatInk(level: i), fill) >= ColorContrast.textAA) }
        let steps = [L.card] + L.heat
        for (a, b) in zip(steps, steps.dropFirst()) { #expect(ratio(a, b) >= 1.2) }
    }
}
