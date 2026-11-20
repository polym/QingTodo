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

// MARK: Calendar heat colors (DESIGN.md of the calendar review spec)

extension Color {
    /// Fill for a heat level; clear for `.none`.
    static func heatFill(_ level: HeatLevel) -> Color {
        guard level != .none else { return .clear }
        let i = level.rawValue - 1
        return Color(light: ColorTokens.Light.heat[i], dark: ColorTokens.Dark.heat[i])
    }

    /// Day number color on a heat fill (or on the empty-selected fill / no fill).
    static func heatInk(_ level: HeatLevel) -> Color {
        guard level != .none else { return Color(light: ColorTokens.Light.textPrimary, dark: ColorTokens.Dark.textPrimary) }
        return Color(light: ColorTokens.Light.textPrimary, dark: ColorTokens.Dark.heatInk(level: level.rawValue - 1))
    }

    static let heatEmptySelected = Color(light: ColorTokens.Light.heatEmptySelected, dark: ColorTokens.Dark.heatEmptySelected)
    /// Thin outline on the lightest level so it stands apart from "nothing done".
    static let heatLowStroke = Color(red: 79 / 255, green: 114 / 255, blue: 67 / 255).opacity(0.25)
    static let brand = Color(light: ColorTokens.Light.brand, dark: ColorTokens.Dark.brand)
    /// "Today" tag text on `brandTint`.
    static let todayTagText = Color(light: ColorTokens.Light.brandDeep, dark: ColorTokens.Dark.brand)
    static let stripBackground = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 30 / 255, green: 33 / 255, blue: 28 / 255, alpha: 0.6)
            : UIColor(red: 248 / 255, green: 250 / 255, blue: 246 / 255, alpha: 0.6)
    })

    /// Light-mode shadow under the selected circle, stronger on deeper levels.
    static func heatSelectionShadow(_ level: HeatLevel) -> Color {
        let alpha: [Double] = [0.12, 0.28, 0.30, 0.35, 0.45]
        return level == .none
            ? Color.black.opacity(alpha[0])
            : Color(red: 79 / 255, green: 114 / 255, blue: 67 / 255).opacity(alpha[level.rawValue])
    }
}

// MARK: Task page colors (task-page DESIGN.md)

private typealias LT = ColorTokens.Light
private typealias DK = ColorTokens.Dark

extension Color {
    /// Checkbox stroke, tag fill and panel stripe for a priority.
    static func priority(_ priority: TaskPriority) -> Color {
        switch priority {
        case .high: Color(light: LT.priorityHigh, dark: DK.priorityHigh)
        case .medium: Color(light: LT.priorityMedium, dark: DK.priorityMedium)
        case .low: Color(light: LT.priorityLow, dark: DK.priorityLow)
        case .none: Color(light: LT.priorityNone, dark: DK.priorityNone)
        }
    }

    /// Start of a task card's gradient; plain card color without a priority.
    static func priorityTint(_ priority: TaskPriority) -> Color {
        switch priority {
        case .high: Color(light: LT.priorityTints[0], dark: DK.priorityTints[0])
        case .medium: Color(light: LT.priorityTints[1], dark: DK.priorityTints[1])
        case .low: Color(light: LT.priorityTints[2], dark: DK.priorityTints[2])
        case .none: .card
        }
    }

    static let card = Color(light: LT.card, dark: DK.card)
    static let onPriority = Color(light: LT.onPriority, dark: DK.onPriority)
    static let brandCheck = Color(light: LT.brandCheck, dark: DK.brandCheck)
    static let cardDone = Color(light: LT.cardDone, dark: DK.cardDone)
    static let textDone = Color(light: LT.textDone, dark: DK.textDone)
    static let surfaceChip = Color(light: LT.surfaceChip, dark: DK.surfaceChip)
    static let surfaceNote = Color(light: LT.surfaceNote, dark: DK.surfaceNote)
    static let badgeFill = Color(light: LT.badgeFill, dark: DK.badgeFill)
    static let badgeText = Color(light: LT.badgeText, dark: DK.badgeText)
    static let badgeGoalFill = Color(light: LT.badgeGoalFill, dark: DK.badgeGoalFill)

    // Goals tab (goal-progress DESIGN.md, bento).
    static let goalInk = Color(light: LT.goalInk, dark: DK.goalInk)
    static let goalInkSecondary = Color(light: LT.goalInkSecondary, dark: DK.goalInkSecondary)
    static let goalLime = Color(light: LT.goalLime, dark: DK.goalLime)
    static let goalPage = Color(light: LT.goalPage, dark: DK.goalPage)
    /// Fill of the +N button and the new goal capsule: ink in light mode, lime in dark.
    static let goalAction = Color(light: LT.goalInk, dark: DK.goalLime)
    /// Text on `goalAction`.
    static let onGoalAction = Color(light: 0xFFFFFF, dark: LT.goalInk)

    /// Caption under "转入收集箱" on `goalAction` (ideas DESIGN.md, action-caption).
    static let actionCaption = Color(light: LT.actionCaption, dark: DK.actionCaption)
    /// Delete button text on the Ideas action sheet.
    static let destructiveText = Color(light: LT.destructiveText, dark: DK.destructiveText)

    static func goal(_ color: GoalColor) -> Color {
        Color(light: LT.goalColors[color.index], dark: DK.goalColors[color.index])
    }

    /// Overview card gradient for a page of the Tasks tab, start then end.
    static func hero(_ page: TaskPage) -> [Color] {
        let (light, dark) = page == .taskCenter ? (LT.heroCenter, DK.heroCenter) : (LT.heroInbox, DK.heroInbox)
        return zip(light, dark).map { Color(light: $0, dark: $1) }
    }
}
