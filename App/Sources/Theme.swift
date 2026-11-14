import QingCore
import SwiftUI
import UIKit

// Colors come from QingCore's ColorTokens so the values the UI uses are the ones
// covered by the contrast tests.

extension Color {
    static let brandTint = Color(light: ColorTokens.Light.brandTint, dark: ColorTokens.Dark.brandTint)
    static let textSecondary = Color(light: ColorTokens.Light.textSecondary, dark: ColorTokens.Dark.textSecondary)
    static let pageTop = Color(light: ColorTokens.Light.pageTop, dark: ColorTokens.Dark.page)
    static let pageBottom = Color(light: ColorTokens.Light.pageBottom, dark: ColorTokens.Dark.page)
    static let overdueBadgeText = Color(light: ColorTokens.Light.overdueBadgeText, dark: ColorTokens.Dark.overdueBadgeText)
    static let overdueBadgeFill = Color(light: ColorTokens.Light.overdueBadgeFill, dark: ColorTokens.Dark.overdueBadgeFill)
    /// Glyph drawn on top of the brand color (FAB "+", selected day number).
    static let onBrand = Color(light: 0xFFFFFF, dark: ColorTokens.Dark.page)

    init(light: UInt32, dark: UInt32) {
        self.init(uiColor: UIColor { traits in
            UIColor(hex: traits.userInterfaceStyle == .dark ? dark : light)
        })
    }
}

extension UIColor {
    convenience init(hex: UInt32) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: 1
        )
    }
}

extension View {
    /// Soft vertical green page background (spec 8.2 `bg.page`).
    func pageBackground() -> some View {
        background(
            LinearGradient(colors: [.pageTop, .pageBottom], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
        )
    }
}

/// Shrinks to 0.92 while pressed (spec 8.6 FAB).
struct PressScaleStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.92 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.6), value: configuration.isPressed)
    }
}
