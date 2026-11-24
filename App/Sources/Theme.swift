import QingCore
import SwiftUI
import UIKit

// Colors come from QingCore's ColorTokens so the values the UI uses are the ones
// covered by the contrast tests.

extension Color {
    static let brandTint = Color(light: ColorTokens.Light.brandTint, dark: ColorTokens.Dark.brandTint)
    static let textSecondary = Color(light: ColorTokens.Light.textSecondary, dark: ColorTokens.Dark.textSecondary)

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
    /// Flat `goal-page` background shared by every tab (unify DESIGN.md).
    func pageBackground() -> some View {
        background(Color.goalPage.ignoresSafeArea())
    }
}

// MARK: Calendar heat colors (unify DESIGN.md)

extension Color {
    /// Fill for a heat level; clear for `.none`.
    static func heatFill(_ level: HeatLevel) -> Color {
        guard level != .none else { return .clear }
        let i = level.rawValue - 1
        return Color(light: ColorTokens.Light.heat[i], dark: ColorTokens.Dark.heat[i])
    }

    /// Day number color on a heat fill: ink, reversed on the top level.
    static func heatInk(_ level: HeatLevel) -> Color {
        guard level != .none else { return .goalInk }
        let i = level.rawValue - 1
        return Color(light: ColorTokens.Light.heatInk(level: i), dark: ColorTokens.Dark.heatInk(level: i))
    }

    /// Thin inner outline on the lightest level so it stands apart from "nothing done".
    static let heatLowStroke = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(hex: ColorTokens.Dark.goalInk).withAlphaComponent(0.35)
            : UIColor(hex: ColorTokens.Light.goalInk).withAlphaComponent(0.30)
    })
    static let brand = Color(light: ColorTokens.Light.brand, dark: ColorTokens.Dark.brand)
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

    static let card = Color(light: LT.card, dark: DK.card)
    static let onPriority = Color(light: LT.onPriority, dark: DK.onPriority)
    static let textDone = Color(light: LT.textDone, dark: DK.textDone)
    static let surfaceChip = Color(light: LT.surfaceChip, dark: DK.surfaceChip)
    static let surfaceNote = Color(light: LT.surfaceNote, dark: DK.surfaceNote)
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

    /// Ink that stays ink in dark mode, for text on lime.
    static let inkFixed = Color(light: LT.goalInk, dark: LT.goalInk)
    /// Button on the overview block: lime in light; in dark the block turns light and the
    /// button flips to dark with lime text (ideas DESIGN.md overview-block).
    static let overviewButton = Color(light: LT.goalLime, dark: DK.goalPage)
    static let onOverviewButton = Color(light: LT.goalInk, dark: DK.goalLime)
    /// Progress ring on the overview block: lime on ink, ink on the light dark-mode block.
    static let ringFill = Color(light: LT.goalLime, dark: LT.goalInk)
}
