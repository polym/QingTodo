import Foundation

/// WCAG 2.x contrast ratio between two sRGB colors given as 0xRRGGBB.
public enum ColorContrast {
    /// AA minimum for body text.
    public static let textAA = 4.5
    /// AA minimum for large text and meaningful graphics such as icons.
    public static let graphicAA = 3.0

    public static func ratio(_ a: UInt32, _ b: UInt32) -> Double {
        let la = luminance(a)
        let lb = luminance(b)
        return (max(la, lb) + 0.05) / (min(la, lb) + 0.05)
    }

    static func luminance(_ hex: UInt32) -> Double {
        func channel(_ shift: UInt32) -> Double {
            let c = Double((hex >> shift) & 0xFF) / 255
            return c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * channel(16) + 0.7152 * channel(8) + 0.0722 * channel(0)
    }
}

/// Color tokens used by the app (light and dark), kept here so contrast is tested.
/// Values that differ from spec section 8.2 were darkened to meet AA (spec section 9).
public enum ColorTokens {
    // Paper palette (ux-QingTodo-palette-2026-11-24 DESIGN.md): warm paper neutrals and one
    // sunset orange. Older names (goalInk, goalPage, surfaceChip ...) keep their roles.
    public enum Light {
        public static let goalPage: UInt32 = 0xF6F1EA
        public static let card: UInt32 = 0xFFFDF9
        public static let goalInk: UInt32 = 0x2A2420
        public static let textPrimary: UInt32 = goalInk
        public static let goalInkSecondary: UInt32 = 0x665D56
        public static let textSecondary: UInt32 = goalInkSecondary
        public static let textDone: UInt32 = 0x7A716A
        /// Badge fill, chip fill and segmented track (`line`).
        public static let surfaceChip: UInt32 = 0xECE5DB
        public static let surfaceNote: UInt32 = surfaceChip

        /// Fills and graphics; text on it is ink, not white (white is only 2.85).
        public static let accent: UInt32 = 0xF25A2C
        /// Top of the button gradient.
        public static let accentTop: UInt32 = 0xFF6A3D
        /// Orange used as text: big numbers, selected tab, status tags.
        public static let accentText: UInt32 = 0xB83A15
        public static let onAccent: UInt32 = 0x2A2420
        public static let accentSoft: UInt32 = 0xFFE9DF
        public static let barTrack: UInt32 = 0xF2E4D9

        /// The overview anchor: the one warm brown block per page (palette DESIGN.md `overview`).
        public static let anchorTop: UInt32 = 0x4A372C
        public static let anchorBottom: UInt32 = 0x3A2C24
        /// Text on the anchor, in both modes.
        public static let onAnchor: UInt32 = 0xFBF3EC
        public static let onAnchorSecondary: UInt32 = 0xD9C9BC
        public static let anchorNumber: UInt32 = 0xFF9A70
        public static let anchorTagText: UInt32 = 0xFFD4BF

        /// Kept for the date picker tint and older call sites.
        public static let brand: UInt32 = accentText
        public static let brandTint: UInt32 = accentSoft
        public static let goalLime: UInt32 = accentSoft
        public static let badgeGoalFill: UInt32 = accentSoft

        /// Calendar heat fills for `HeatLevel.low ... .top`, orange by lightness.
        public static let heat: [UInt32] = [0xFFE3D6, 0xFFBFA3, 0xFF8F66, 0xC9421A]
        /// Number color for a heat fill index (0 = low ... 3 = top): white on the darkest.
        public static func heatInk(level index: Int) -> UInt32 {
            index == 3 ? 0xFFFFFF : goalInk
        }

        // Priority: only high is orange; medium, low and none are gray strokes and text.
        public static let priorityHigh: UInt32 = accent
        public static let priorityMedium: UInt32 = goalInkSecondary
        public static let priorityLow: UInt32 = goalInkSecondary
        public static let priorityNone: UInt32 = goalInkSecondary
        public static let priorityTags = [priorityHigh, priorityMedium, priorityLow]
        public static let onPriority: UInt32 = onAccent

        /// Delete button text; system red is not AA on the chip fill.
        public static let destructiveText: UInt32 = 0xC80014
        /// Caption under the main button; ink like the label, set apart by size.
        public static let actionCaption: UInt32 = onAccent
        /// Stored goal colors; no longer drawn, kept so saved data still maps.
        public static let goalColors: [UInt32] = [0xBFEBD6, 0xFFD8C2, 0xDCD3FF, 0xCFE6FF, 0xFFF1B8, 0xFFD3DE]
    }

    public enum Dark {
        public static let goalPage: UInt32 = 0x1C1815
        public static let page: UInt32 = goalPage
        public static let card: UInt32 = 0x2A2420
        public static let goalInk: UInt32 = 0xF4EEE8
        public static let textPrimary: UInt32 = goalInk
        public static let goalInkSecondary: UInt32 = 0xB8ADA3
        public static let textSecondary: UInt32 = goalInkSecondary
        public static let textDone: UInt32 = 0x978C83
        public static let surfaceChip: UInt32 = 0x3A322C
        public static let surfaceNote: UInt32 = surfaceChip

        public static let accent: UInt32 = 0xFF8A5C
        public static let accentTop: UInt32 = 0xFF9A70
        public static let accentText: UInt32 = accent
        public static let onAccent: UInt32 = 0x2A2420
        public static let accentSoft: UInt32 = 0x4A2C20
        public static let barTrack: UInt32 = 0x3E332C
        /// Lighter than the cards, so the anchor still stands out on a dark page.
        public static let anchorTop: UInt32 = 0x5A4436
        public static let anchorBottom: UInt32 = 0x47362B
        public static let anchorNumber: UInt32 = 0xFFA57E

        public static let brand: UInt32 = accent
        public static let brandTint: UInt32 = accentSoft
        public static let goalLime: UInt32 = accentSoft
        public static let badgeGoalFill: UInt32 = accentSoft

        public static let heat: [UInt32] = [0x3D2820, 0x6B3622, 0xB44D27, 0xFF8A5C]
        /// Number color for a dark heat fill index: ink on the bright top level.
        public static func heatInk(level index: Int) -> UInt32 {
            index == 3 ? onAccent : goalInk
        }

        public static let priorityHigh: UInt32 = accent
        public static let priorityMedium: UInt32 = goalInkSecondary
        public static let priorityLow: UInt32 = goalInkSecondary
        public static let priorityNone: UInt32 = goalInkSecondary
        public static let priorityTags = [priorityHigh, priorityMedium, priorityLow]
        public static let onPriority: UInt32 = onAccent

        public static let destructiveText: UInt32 = 0xFF8A80
        /// Caption under the main button; ink like the label, set apart by size.
        public static let actionCaption: UInt32 = onAccent
        public static let goalColors: [UInt32] = [0x1F3A2E, 0x45291C, 0x2E2850, 0x1B2E44, 0x3B3417, 0x43222C]
    }
}
