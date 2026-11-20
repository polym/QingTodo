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
    public enum Light {
        public static let pageTop: UInt32 = 0xF2F8EE
        public static let pageBottom: UInt32 = 0xEEF4EA
        public static let card: UInt32 = 0xFFFFFF
        /// Spec `brand.primary` is 0x8BAF7C (about 2.5:1 on white); darkened for AA text.
        public static let brand: UInt32 = 0x4F7243
        public static let brandTint: UInt32 = 0xD3E3C8
        public static let textPrimary: UInt32 = 0x1C1C1C
        /// Spec suggests 0x6B7068 in section 9.
        public static let textSecondary: UInt32 = 0x6B7068
        /// Soft "overdue" badge in the task center: warm, not red.
        public static let overdueBadgeText: UInt32 = 0x7A5418
        public static let overdueBadgeFill: UInt32 = 0xF5E9D6
        /// Calendar "today" tag text on `brandTint`; `brand` there is only 4.08:1.
        public static let brandDeep: UInt32 = 0x3F5C35
        /// Calendar heat fills for `HeatLevel.low ... .top`. Day numbers on them use `textPrimary`.
        public static let heat: [UInt32] = [0xE3EEDC, 0xC5DBB8, 0x9DC088, 0x6E9A5C]
        /// Fill of a selected day with nothing completed, so the selection circle shows.
        public static let heatEmptySelected: UInt32 = 0xE3E7DF

        // Task page (task-page DESIGN.md). Priority arrays run high, medium, low.
        public static let priorityHigh: UInt32 = 0xCD4A43
        public static let priorityMedium: UInt32 = 0xAB651A
        public static let priorityLow: UInt32 = 0x3776D0
        public static let priorityNone: UInt32 = 0x7C8577
        public static let priorityTags = [priorityHigh, priorityMedium, priorityLow]
        public static let priorityTints: [UInt32] = [0xFDECEB, 0xFCF0E1, 0xE7EFFC]
        public static let onPriority: UInt32 = 0xFFFFFF
        public static let brandCheck: UInt32 = 0x6E9A5E
        public static let cardDone: UInt32 = 0xF8FBF7
        public static let textDone: UInt32 = 0x70756E
        public static let surfaceChip: UInt32 = 0xF0F3EC
        public static let surfaceNote: UInt32 = 0xF6F8F3

        // Goals tab (goal-progress DESIGN.md, bento). `goalColors` follows `GoalColor.allCases`.
        public static let goalInk: UInt32 = 0x18201A
        public static let goalInkSecondary: UInt32 = 0x4A524C
        public static let goalLime: UInt32 = 0xC8F169
        /// Delete button text (ideas DESIGN.md); system red is only 3.16 on surface-chip.
        public static let destructiveText: UInt32 = 0xD70015
        public static let actionCaption: UInt32 = 0xC4C9C0
        public static let goalPage: UInt32 = 0xF7F8F4
        public static let goalColors: [UInt32] = [0xBFEBD6, 0xFFD8C2, 0xDCD3FF, 0xCFE6FF, 0xFFF1B8, 0xFFD3DE]
        public static let badgeFill: UInt32 = 0xEEF1EB
        public static let badgeText: UInt32 = 0x666B63
        public static let badgeGoalFill: UInt32 = 0xE3EDDC
        /// Overview card gradients, start then end.
        public static let heroCenter: [UInt32] = [0x4F7243, 0x3A8271]
        public static let heroInbox: [UInt32] = [0xA46925, 0x937036]
    }

    public enum Dark {
        public static let page: UInt32 = 0x121411
        public static let card: UInt32 = 0x1E211C
        public static let brand: UInt32 = 0x9CC28C
        public static let brandTint: UInt32 = 0x34442D
        public static let textPrimary: UInt32 = 0xF2F2F2
        public static let textSecondary: UInt32 = 0xA3A89F
        public static let overdueBadgeText: UInt32 = 0xE8C48A
        public static let overdueBadgeFill: UInt32 = 0x3A2E1C
        /// Heat fills get brighter with more done. The two lighter ones take `textPrimary`.
        public static let heat: [UInt32] = [0x2A3826, 0x3E5735, 0x6E9A5C, 0x9CC28C]
        public static let heatEmptySelected: UInt32 = 0x2A2E28
        /// Day number color on the two brightest dark heat fills.
        public static let heatInkDark: UInt32 = 0x121411

        // Task page (task-page DESIGN.md). Priority arrays run high, medium, low.
        public static let priorityHigh: UInt32 = 0xFF8A80
        public static let priorityMedium: UInt32 = 0xF0AE5E
        public static let priorityLow: UInt32 = 0x7EB0FF
        public static let priorityNone: UInt32 = 0x8E9689
        public static let priorityTags = [priorityHigh, priorityMedium, priorityLow]
        public static let priorityTints: [UInt32] = [0x3A2422, 0x3A2E1C, 0x1F2B3D]
        public static let onPriority: UInt32 = 0x121411
        public static let brandCheck: UInt32 = 0x9CC28C
        public static let cardDone: UInt32 = 0x191C18
        public static let textDone: UInt32 = 0x8E948A
        public static let surfaceChip: UInt32 = 0x2A2E27
        public static let surfaceNote: UInt32 = 0x252922
        public static let badgeFill: UInt32 = 0x2A2E27
        public static let badgeText: UInt32 = 0xA3A89F
        public static let badgeGoalFill: UInt32 = 0x2C3A27
        public static let heroCenter: [UInt32] = [0x2F4A28, 0x2A5E52]
        public static let heroInbox: [UInt32] = [0x6B4517, 0x6A5225]

        /// Number color for a dark heat fill index (0 = low ... 3 = top).
        public static func heatInk(level index: Int) -> UInt32 {
            index >= 2 ? heatInkDark : textPrimary
        }

        // Goals tab. The +N button and the new goal capsule use lime with `Light.goalInk` text.
        public static let goalInk: UInt32 = 0xF2F2F2
        public static let goalInkSecondary: UInt32 = 0xC4C9C0
        public static let goalLime: UInt32 = 0xC8F169
        public static let destructiveText: UInt32 = 0xFF8A80
        public static let actionCaption: UInt32 = 0x44542E
        public static let goalPage: UInt32 = 0x121411
        public static let goalColors: [UInt32] = [0x1F3A2E, 0x45291C, 0x2E2850, 0x1B2E44, 0x3B3417, 0x43222C]
    }
}
