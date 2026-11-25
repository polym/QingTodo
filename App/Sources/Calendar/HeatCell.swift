import QingCore
import SwiftUI

/// A day square colored by how much was done. It keeps its shape and size when selected (the
/// selection is the orange bar under it, `SelectionBar`); today gets an orange outer ring.
struct HeatCell: View {
    let day: Date
    let count: Int
    var isSelected = false
    var isToday = false
    var isFuture = false
    /// Open tasks due on this (future) day; shown as a small dot inside the cell.
    var plannedCount = 0
    var size: CGFloat = 36

    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor
    @Environment(\.legibilityWeight) private var legibilityWeight

    private var level: HeatLevel { isFuture ? .none : HeatLevel(count: count) }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 11, style: .continuous)
        VStack(spacing: 0) {
            // The bare number: `.dateTime.day()` renders "15日" in Chinese.
            Text(verbatim: "\(Calendar.current.component(.day, from: day))")
                .font(.subheadline.monospacedDigit())
                .fontWeight(numberWeight)
                .fontDesign(.rounded)
            if differentiateWithoutColor && level != .none {
                Text("\(count)")
                    .font(.caption2.monospacedDigit())
            }
        }
        .foregroundStyle(Color.heatInk(level))
        // Two lines must fit the 36pt cell.
        .dynamicTypeSize(...(differentiateWithoutColor ? DynamicTypeSize.xLarge : .xxxLarge))
        .frame(width: size, height: size)
        .background(shape.fill(fill))
        .overlay(shape.strokeBorder(strokeColor, lineWidth: strokeWidth))
        .overlay(alignment: .topTrailing) {
            if isFuture && plannedCount > 0 {
                Circle()
                    .fill(Color.textSecondary)
                    .frame(width: 5, height: 5)
                    .padding(4)
                    .accessibilityHidden(true)
            }
        }
        .overlay {
            // Today: a 2pt card-colored gap, then a 2pt orange ring, outside the cell so it
            // still shows on the orange heat fills.
            if isToday {
                shape.inset(by: -3).stroke(Color.goalAction, lineWidth: 2)
            }
        }
        .accessibilityIgnoresInvertColors()
    }

    private var fill: Color {
        if level == .none { return .clear }
        return .heatFill(level)
    }

    private var strokeColor: Color {
        if contrast == .increased { return .goalInkSecondary }
        return level == .low ? .heatLowStroke : .clear
    }

    private var strokeWidth: CGFloat { 1 }

    private var numberWeight: Font.Weight {
        let strong = isSelected || isToday
        if legibilityWeight == .bold { return strong ? .heavy : .semibold }
        return strong ? .bold : .regular
    }
}

/// Accessibility text shared by week-strip and month cells.
enum DayAccessibility {
    static func label(_ day: Date, isToday: Bool) -> String {
        let title = CalendarFormat.dayTitle(day)
        return isToday ? "今天，\(title)" : title
    }

    static func value(count: Int, isFuture: Bool, plannedCount: Int = 0) -> String {
        if isFuture { return plannedCount > 0 ? "已安排 \(plannedCount) 项" : "还没到" }
        return count == 0 ? "没有完成记录" : "完成 \(count) 件事"
    }

    static func largeContent(_ day: Date, count: Int, isFuture: Bool, plannedCount: Int = 0) -> String {
        let date = CalendarFormat.dayTitle(day)
        if isFuture { return plannedCount > 0 ? "\(date) · 已安排 \(plannedCount) 项" : date }
        return "\(date) · 完成 \(count) 件"
    }
}

/// The selected day's mark: a short orange bar under its cell (palette DESIGN.md, option A).
struct SelectionBar: View {
    var visible: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Capsule()
            .fill(Color.goalAction)
            .frame(width: visible ? 16 : 4, height: 3.5)
            .opacity(visible ? 1 : 0)
            .animation(reduceMotion ? .easeInOut(duration: 0.2) : .snappy(duration: 0.25), value: visible)
            .accessibilityHidden(true)
    }
}
