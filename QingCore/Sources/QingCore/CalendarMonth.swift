import Foundation

/// Month grid layout for the Calendar tab.
public enum CalendarMonth {
    /// Days of the month containing `date`, padded with nils so the grid is whole weeks
    /// starting on `firstWeekday` (1 = Sunday, 2 = Monday). Each day is its start of day.
    public static func grid(containing date: Date, firstWeekday: Int, calendar: Calendar = .current) -> [Date?] {
        guard let interval = calendar.dateInterval(of: .month, for: date),
              let range = calendar.range(of: .day, in: .month, for: date)
        else { return [] }

        let first = interval.start
        let leading = (calendar.component(.weekday, from: first) - firstWeekday + 7) % 7
        var cells: [Date?] = Array(repeating: nil, count: leading)
        for offset in 0..<range.count {
            cells.append(calendar.date(byAdding: .day, value: offset, to: first))
        }
        let trailing = (7 - cells.count % 7) % 7
        cells.append(contentsOf: Array(repeating: nil, count: trailing))
        return cells
    }

    /// Very short weekday symbols ordered from `firstWeekday`.
    public static func weekdaySymbols(firstWeekday: Int, calendar: Calendar = .current) -> [String] {
        let symbols = calendar.veryShortStandaloneWeekdaySymbols
        let shift = (firstWeekday - 1) % symbols.count
        return Array(symbols[shift...] + symbols[..<shift])
    }

    /// Whole weeks covering the month containing `date`, starting on `firstWeekday`.
    /// Unlike `grid`, days of the neighboring months fill the first and last weeks,
    /// so a folded calendar can show any one of these weeks complete.
    public static func weeks(containing date: Date, firstWeekday: Int, calendar: Calendar = .current) -> [[Date]] {
        guard let first = calendar.dateInterval(of: .month, for: date)?.start,
              let count = calendar.range(of: .day, in: .month, for: date)?.count else { return [] }
        let lead = (calendar.component(.weekday, from: first) - firstWeekday + 7) % 7
        guard let start = calendar.date(byAdding: .day, value: -lead, to: first) else { return [] }
        let rows = (lead + count + 6) / 7
        return (0..<rows).map { row in
            (0..<7).compactMap { calendar.date(byAdding: .day, value: row * 7 + $0, to: start) }
        }
    }

    /// First day of the month `value` months away from the month containing `date`.
    public static func month(byAdding value: Int, to date: Date, calendar: Calendar = .current) -> Date? {
        guard let start = calendar.dateInterval(of: .month, for: date)?.start else { return nil }
        return calendar.date(byAdding: .month, value: value, to: start)
    }
}
