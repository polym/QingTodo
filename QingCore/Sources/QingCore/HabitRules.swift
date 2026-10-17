import Foundation

/// Check-ins are stored as local-date keys ("yyyy-MM-dd") so a day means the same
/// thing regardless of the time a check-in was made.
public enum HabitDay {
    public static func key(for date: Date, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    /// Start of the day for a key, or nil if the key is not a valid date.
    public static func date(from key: String, calendar: Calendar = .current) -> Date? {
        let parts = key.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        let components = DateComponents(year: parts[0], month: parts[1], day: parts[2])
        guard let date = calendar.date(from: components),
              key == self.key(for: date, calendar: calendar)
        else { return nil }
        return date
    }
}

public enum HabitStreak {
    /// Consecutive checked days ending today. If today is not checked yet the streak
    /// counts from yesterday, so an unchecked today does not break it.
    public static func current(_ keys: Set<String>, today: Date, calendar: Calendar = .current) -> Int {
        var day = calendar.startOfDay(for: today)
        if !keys.contains(HabitDay.key(for: day, calendar: calendar)) {
            guard let yesterday = calendar.date(byAdding: .day, value: -1, to: day) else { return 0 }
            day = yesterday
        }
        var count = 0
        while keys.contains(HabitDay.key(for: day, calendar: calendar)) {
            count += 1
            guard let previous = calendar.date(byAdding: .day, value: -1, to: day) else { break }
            day = previous
        }
        return count
    }

    /// Longest run of consecutive checked days.
    public static func longest(_ keys: Set<String>, calendar: Calendar = .current) -> Int {
        let days = keys.compactMap { HabitDay.date(from: $0, calendar: calendar) }.sorted()
        var best = 0
        var run = 0
        var previous: Date?
        for day in days {
            if let previous, calendar.dateComponents([.day], from: previous, to: day).day == 1 {
                run += 1
            } else {
                run = 1
            }
            best = max(best, run)
            previous = day
        }
        return best
    }

    /// Checked days in the month containing `date`.
    public static func count(_ keys: Set<String>, inMonthOf date: Date, calendar: Calendar = .current) -> Int {
        let prefix = String(HabitDay.key(for: date, calendar: calendar).prefix(8))
        return keys.filter { $0.hasPrefix(prefix) }.count
    }
}

public enum HabitRules {
    /// Check-ins can be added or removed for today and past days, never the future.
    public static func canToggle(_ day: Date, today: Date, calendar: Calendar = .current) -> Bool {
        calendar.startOfDay(for: day) <= calendar.startOfDay(for: today)
    }

    public static func name(from input: String) -> String? {
        ListRules.name(from: input)
    }
}
