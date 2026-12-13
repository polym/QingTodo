import Foundation

/// Rules shared by the pickers that move a past record to another time: a check-in in the
/// goal log and a completed task's completion time.
public enum TimeMove {
    /// Times a record may move to: the whole past (so history can be backfilled) up to
    /// "now", or up to `notAfter` when that is earlier (a finished goal's completion).
    public static func range(notAfter: Date? = nil, now: Date) -> ClosedRange<Date> {
        Date.distantPast...min(now, notAfter ?? now)
    }

    /// The time-sheet's day and wheel time combined: `day`'s date at `time`'s hour and
    /// minute, whole minutes. A time the day skips (a spring-forward gap) becomes the next
    /// valid time.
    public static func moveDate(day: Date, time: Date, calendar: Calendar = .current) -> Date {
        let parts = calendar.dateComponents([.hour, .minute], from: time)
        return calendar.date(bySettingHour: parts.hour ?? 0, minute: parts.minute ?? 0, second: 0, of: day) ?? day
    }

    /// "今天", "昨天" or "前天"; nil for other days, which show their date instead.
    public static func dayWord(_ date: Date, now: Date, calendar: Calendar = .current) -> String? {
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: date), to: calendar.startOfDay(for: now)).day
        switch days {
        case 0: return "今天"
        case 1: return "昨天"
        case 2: return "前天"
        default: return nil
        }
    }

    /// Why a record cannot move to `date`, shown next to the picker; nil when it can (see
    /// `range`).
    public static func problem(_ date: Date, notAfter: Date? = nil, now: Date, calendar: Calendar = .current) -> String? {
        guard !range(notAfter: notAfter, now: now).contains(date) else { return nil }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        if let notAfter, notAfter < now {
            formatter.dateFormat = "M月d日 HH:mm"
            return "晚于完成时间（\(formatter.string(from: notAfter))），请选更早的时间"
        }
        formatter.dateFormat = "HH:mm"
        return "晚于现在（\(formatter.string(from: now))），请选更早的时间"
    }

    /// The time-sheet's save button: "改到 今天 08:00", or "改到 11月25日 22:00" for older
    /// days (no weekday, unlike the 日期 row).
    public static func buttonTitle(_ date: Date, now: Date, calendar: Calendar = .current) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.dateFormat = "HH:mm"
        let time = formatter.string(from: date)
        formatter.dateFormat = "M月d日"
        return "改到 \(dayWord(date, now: now, calendar: calendar) ?? formatter.string(from: date)) \(time)"
    }
}
