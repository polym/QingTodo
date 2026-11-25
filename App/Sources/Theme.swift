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
    /// Warm paper page with a faint grain, shared by every tab (palette DESIGN.md `page`).
    func pageBackground() -> some View {
        background(PaperBackground().ignoresSafeArea())
    }

    /// The page's one anchor, the overview block: a warm brown gradient with a deeper shadow,
    /// lighter than the cards in dark mode (palette DESIGN.md `overview`).
    func anchorCard(cornerRadius: CGFloat) -> some View {
        modifier(AnchorCard(shape: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)))
    }

    /// A sheet of warm paper: card fill, a tight and a soft shadow, a 1pt top highlight
    /// (palette DESIGN.md `paper-card`). Increased contrast swaps the depth for a border.
    func paperCard(cornerRadius: CGFloat) -> some View {
        modifier(PaperCard(shape: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)))
    }
}

struct PaperCard<S: InsettableShape>: ViewModifier {
    let shape: S

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast

    func body(content: Content) -> some View {
        let dark = colorScheme == .dark
        let tint = dark ? Color.black : Color(red: 80 / 255, green: 50 / 255, blue: 20 / 255)
        content
            .background(Color.card, in: shape)
            .overlay {
                if contrast == .increased {
                    shape.strokeBorder(Color.goalInkSecondary, lineWidth: 1)
                } else {
                    // Top highlight: a thin light edge, like the cut side of thick paper.
                    shape.inset(by: 0.5).stroke(
                        LinearGradient(colors: [.white.opacity(dark ? 0.06 : 0.9), .clear], startPoint: .top, endPoint: .center),
                        lineWidth: 1
                    )
                }
            }
            .shadow(color: tint.opacity(dark ? 0.4 : 0.08), radius: 1, y: 1)
            .shadow(color: tint.opacity(dark ? 0.5 : 0.14), radius: 10, y: 8)
    }
}

struct AnchorCard<S: InsettableShape>: ViewModifier {
    let shape: S

    @Environment(\.colorSchemeContrast) private var contrast

    func body(content: Content) -> some View {
        content
            .foregroundStyle(Color.onAnchor)
            .background(LinearGradient(colors: [.anchorTop, .anchorBottom], startPoint: .top, endPoint: .bottom), in: shape)
            .overlay {
                if contrast == .increased { shape.strokeBorder(Color.onAnchorSecondary, lineWidth: 1) }
            }
            .shadow(color: .black.opacity(0.45), radius: 10, y: 8)
    }
}

/// Page color with a tiled noise texture; plain color under increased contrast or
/// reduce transparency.
struct PaperBackground: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        Color.goalPage.overlay {
            if contrast != .increased && !reduceTransparency {
                Image(uiImage: PaperGrain.image)
                    .resizable(resizingMode: .tile)
                    .opacity(colorScheme == .dark ? 0.04 : 0.06)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
    }
}

enum PaperGrain {
    /// 128pt of random gray dots, made once. ponytail: fixed seed so the grain does not shift between launches.
    static let image: UIImage = {
        let size = 128
        var rng = SplitMix(seed: 7)
        var pixels = [UInt8](repeating: 0, count: size * size * 4)
        for i in 0..<(size * size) {
            let v = UInt8(rng.next() % 256)
            pixels[i * 4] = v; pixels[i * 4 + 1] = v; pixels[i * 4 + 2] = v; pixels[i * 4 + 3] = 255
        }
        let provider = CGDataProvider(data: Data(pixels) as CFData)!
        let cg = CGImage(width: size, height: size, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: size * 4,
                         space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue),
                         provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)!
        return UIImage(cgImage: cg)
    }()

    private struct SplitMix {
        var state: UInt64
        init(seed: UInt64) { state = seed }
        mutating func next() -> UInt64 {
            state &+= 0x9E3779B97F4A7C15
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
            z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
            return z ^ (z >> 31)
        }
    }
}

extension ShapeStyle where Self == LinearGradient {
    /// Primary button fill: a light top fading into the accent (palette DESIGN.md `button`).
    static var actionFill: LinearGradient {
        LinearGradient(colors: [.accentTop, .goalAction], startPoint: .top, endPoint: .bottom)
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
    /// The one accent (palette DESIGN.md): buttons, checks, progress, high priority, heat.
    static let goalAction = Color(light: LT.accent, dark: DK.accent)
    static let accentTop = Color(light: LT.accentTop, dark: DK.accentTop)
    /// Text on the accent: ink in both modes (white is only 2.85).
    static let onGoalAction = Color(light: LT.onAccent, dark: DK.onAccent)
    /// Orange as text: big numbers, selected tab, status tags.
    static let accentText = Color(light: LT.accentText, dark: DK.accentText)
    static let accentSoft = Color(light: LT.accentSoft, dark: DK.accentSoft)
    static let barTrack = Color(light: LT.barTrack, dark: DK.barTrack)
    static let anchorTop = Color(light: LT.anchorTop, dark: DK.anchorTop)
    static let anchorBottom = Color(light: LT.anchorBottom, dark: DK.anchorBottom)
    static let onAnchor = Color(light: LT.onAnchor, dark: LT.onAnchor)
    static let onAnchorSecondary = Color(light: LT.onAnchorSecondary, dark: LT.onAnchorSecondary)
    static let anchorNumber = Color(light: LT.anchorNumber, dark: DK.anchorNumber)
    static let anchorTagText = Color(light: LT.anchorTagText, dark: LT.anchorTagText)

    /// Caption under "转入收集箱" on `goalAction` (ideas DESIGN.md, action-caption).
    static let actionCaption = Color(light: LT.actionCaption, dark: DK.actionCaption)
    /// Delete button text on the Ideas action sheet.
    static let destructiveText = Color(light: LT.destructiveText, dark: DK.destructiveText)

    /// Goal tiles are paper now; the stored color is no longer drawn (palette DESIGN.md).
    static func goal(_ color: GoalColor) -> Color { .card }

    /// Ink on the accent, in both modes.
    static let inkFixed = Color(light: LT.onAccent, dark: DK.onAccent)
}
