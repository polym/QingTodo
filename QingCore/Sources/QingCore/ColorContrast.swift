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

        /// Number color for a dark heat fill index (0 = low ... 3 = top).
        public static func heatInk(level index: Int) -> UInt32 {
            index >= 2 ? heatInkDark : textPrimary
        }
    }
}
