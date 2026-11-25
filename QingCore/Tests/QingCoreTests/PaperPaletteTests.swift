import Testing
@testable import QingCore

/// Contrast table of the paper palette DESIGN.md (ux-QingTodo-palette-2026-11-24).
struct PaperPaletteTests {
    typealias L = ColorTokens.Light
    typealias D = ColorTokens.Dark

    func ratio(_ a: UInt32, _ b: UInt32) -> Double { ColorContrast.ratio(a, b) }

    /// `top` at `alpha` over `bottom`, per channel.
    func blend(_ top: UInt32, _ alpha: Double, over bottom: UInt32) -> UInt32 {
        [16, 8, 0].reduce(0) { result, shift in
            let t = Double((top >> UInt32(shift)) & 0xFF), b = Double((bottom >> UInt32(shift)) & 0xFF)
            return result | (UInt32((t * alpha + b * (1 - alpha)).rounded()) << UInt32(shift))
        }
    }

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

    /// The overview anchor (warm brown, lighter than the cards in dark mode): every text and the
    /// ring meet their minimum on both ends of its gradient.
    @Test func anchorTextMeetsAAOnBothEnds() {
        for (ends, number, accent) in [([L.anchorTop, L.anchorBottom], L.anchorNumber, L.accent),
                                       ([D.anchorTop, D.anchorBottom], D.anchorNumber, D.accent)] {
            for bg in ends {
                #expect(ratio(L.onAnchor, bg) >= ColorContrast.textAA)
                #expect(ratio(L.onAnchorSecondary, bg) >= ColorContrast.textAA)
                // The tag sits on a 24% accent chip over the anchor.
                #expect(ratio(L.anchorTagText, blend(accent, 0.24, over: bg)) >= ColorContrast.textAA)
                #expect(ratio(number, bg) >= ColorContrast.graphicAA)
                #expect(ratio(accent, bg) >= ColorContrast.graphicAA)
            }
        }
        // Light: the darkest block on the page. Dark: lighter than the cards.
        #expect(ratio(L.anchorBottom, L.card) > ratio(L.goalInkSecondary, L.card))
        #expect(ratio(D.anchorTop, D.page) > ratio(D.card, D.page))
    }
}
