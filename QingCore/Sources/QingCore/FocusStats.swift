import Foundation

/// A recorded focus session, independent of persistence.
public struct FocusEntry: Sendable {
    public let taskId: UUID?
    public let endedAt: Date
    public let durationSeconds: Int

    public init(taskId: UUID?, endedAt: Date, durationSeconds: Int) {
        self.taskId = taskId
        self.endedAt = endedAt
        self.durationSeconds = durationSeconds
    }
}

public struct FocusSummary: Equatable, Sendable {
    public let count: Int
    public let totalSeconds: Int
}

public struct FocusDay: Equatable, Sendable {
    /// Start of the day.
    public let day: Date
    public let totalSeconds: Int
}

public struct FocusTaskTotal: Equatable, Sendable {
    public let taskId: UUID
    public let count: Int
    public let totalSeconds: Int
}

/// Aggregations for the focus statistics page. Sessions are attributed to the day they ended.
public enum FocusStats {
    public static func today(_ entries: [FocusEntry], now: Date, calendar: Calendar = .current) -> FocusSummary {
        let todays = entries.filter { calendar.isDate($0.endedAt, inSameDayAs: now) }
        return FocusSummary(count: todays.count, totalSeconds: todays.reduce(0) { $0 + $1.durationSeconds })
    }

    /// Totals for the last `count` days ending today, oldest first, including empty days.
    public static func lastDays(_ count: Int, _ entries: [FocusEntry], now: Date, calendar: Calendar = .current) -> [FocusDay] {
        let today = calendar.startOfDay(for: now)
        var totals: [Date: Int] = [:]
        for entry in entries {
            totals[calendar.startOfDay(for: entry.endedAt), default: 0] += entry.durationSeconds
        }
        return (0..<count).reversed().compactMap { offset in
            guard let day = calendar.date(byAdding: .day, value: -offset, to: today) else { return nil }
            return FocusDay(day: day, totalSeconds: totals[day] ?? 0)
        }
    }

    /// Totals per linked task, largest first; ties go to the task with more sessions.
    public static func byTask(_ entries: [FocusEntry]) -> [FocusTaskTotal] {
        var totals: [UUID: (count: Int, seconds: Int)] = [:]
        for entry in entries {
            guard let id = entry.taskId else { continue }
            totals[id, default: (0, 0)].count += 1
            totals[id, default: (0, 0)].seconds += entry.durationSeconds
        }
        return totals
            .map { FocusTaskTotal(taskId: $0.key, count: $0.value.count, totalSeconds: $0.value.seconds) }
            .sorted {
                if $0.totalSeconds != $1.totalSeconds { return $0.totalSeconds > $1.totalSeconds }
                if $0.count != $1.count { return $0.count > $1.count }
                return $0.taskId.uuidString < $1.taskId.uuidString
            }
    }

    /// "25 分钟", "1 小时 30 分钟", "2 小时".
    public static func format(seconds: Int) -> String {
        let minutes = seconds / 60
        let hours = minutes / 60
        let rest = minutes % 60
        if hours == 0 { return "\(minutes) 分钟" }
        return rest == 0 ? "\(hours) 小时" : "\(hours) 小时 \(rest) 分钟"
    }
}
