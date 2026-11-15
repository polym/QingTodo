import QingCore
import SwiftUI

/// A day square colored by how much was done. When selected it turns into a circle of
/// the same color (week strip only; the month view has no selection).
struct HeatCell: View {
    let day: Date
    let count: Int
    var isSelected = false
    var isFuture = false
    /// Open tasks due on this (future) day; shown as a small dot inside the cell.
    var plannedCount = 0
    var size: CGFloat = 36

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.legibilityWeight) private var legibilityWeight

    private var level: HeatLevel { isFuture ? .none : HeatLevel(count: count) }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: isSelected ? size / 2 : 10, style: .continuous)
        VStack(spacing: 0) {
            // The bare number: `.dateTime.day()` renders "15日" in Chinese.
            Text(verbatim: "\(Calendar.current.component(.day, from: day))")
                .font(.body.monospacedDigit())
                .fontWeight(numberWeight)
            if differentiateWithoutColor && level != .none {
                Text("\(count)")
                    .font(.caption2.monospacedDigit())
            }
        }
        .foregroundStyle(Color.heatInk(level))
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .frame(width: size, height: size)
        .background(shape.fill(fill))
        .overlay(shape.strokeBorder(strokeColor, lineWidth: strokeWidth))
        .overlay(alignment: .bottom) {
            if isFuture && plannedCount > 0 {
                Circle()
                    .fill(Color.textSecondary)
                    .frame(width: 4, height: 4)
                    .padding(.bottom, 4)
                    .accessibilityHidden(true)
            }
        }
        .overlay {
            if isSelected && showsRing {
                shape.inset(by: -3.5).stroke(Color.brand, lineWidth: 1.5)
            }
        }
        .shadow(color: isSelected && colorScheme == .light ? Color.heatSelectionShadow(level) : .clear, radius: 5, y: 3)
        .scaleEffect(isSelected && !reduceMotion ? 1.12 : 1)
        .animation(reduceMotion ? .easeInOut(duration: 0.2) : .spring(response: 0.35, dampingFraction: 0.65), value: isSelected)
        .accessibilityIgnoresInvertColors()
    }

    private var fill: Color {
        if level == .none { return isSelected ? .heatEmptySelected : .clear }
        return .heatFill(level)
    }

    private var showsRing: Bool { colorScheme == .dark || contrast == .increased }

    private var strokeColor: Color {
        if contrast == .increased { return .brand }
        return level == .low ? .heatLowStroke : .clear
    }

    private var strokeWidth: CGFloat { contrast == .increased ? 1 : 0.5 }

    private var numberWeight: Font.Weight {
        if legibilityWeight == .bold { return isSelected ? .heavy : .semibold }
        return isSelected ? .bold : .regular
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
        let date = day.formatted(.dateTime.day().weekday(.wide))
        if isFuture { return plannedCount > 0 ? "\(date) · 已安排 \(plannedCount) 项" : date }
        return "\(date) · 完成 \(count) 件"
    }
}

/// Small brand dot under today's cell.
struct TodayDot: View {
    var visible: Bool

    var body: some View {
        Circle()
            .fill(visible ? Color.brand : .clear)
            .frame(width: 4, height: 4)
            .accessibilityHidden(true)
    }
}
