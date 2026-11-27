import Foundation

/// The overview card at the top of the task center and the Inbox (task-page EXPERIENCE.md,
/// State Patterns). Zero parts are left out of the detail line.
public struct OverviewCard: Equatable, Sendable {
    /// Done out of done + remaining today. Only the task center shows it.
    public struct Ring: Equatable, Sendable {
        public let done: Int
        public let total: Int

        public var fraction: Double { total == 0 ? 0 : Double(done) / Double(total) }
        public var text: String { "\(done)/\(total)" }
    }

    /// "11月15日 · 周日" or "收集箱".
    public let title: String
    public let headline: String
    /// The count shown big, with `unit` after it ("4" "件事还没做"); nil shows `headline`.
    public let number: Int?
    public let unit: String
    public let detail: String?
    public let ring: Ring?
    /// The whole card as one VoiceOver label.
    public let spoken: String

    init(title: String, spokenTitle: String? = nil, headline: String, number: Int? = nil, unit: String = "",
         detail: [String], ring: Ring? = nil) {
        self.title = title
        self.headline = headline
        self.number = number
        self.unit = unit
        self.detail = detail.isEmpty ? nil : detail.joined(separator: " · ")
        self.ring = ring
        self.spoken = ([spokenTitle ?? title, headline] + detail).joined(separator: "，")
    }

    /// Remaining = overdue + due today; done = completed today, not counting tasks a goal generated.
    public static func taskCenter<T: TaskRecord>(_ tasks: some Sequence<T>, now: Date, calendar: Calendar = .current) -> OverviewCard {
        let groups = TodayQuery.taskCenter(tasks, now: now, calendar: calendar)
        let remaining = groups.today.count
        let overdue = groups.today.filter { groups.isOverdue($0) }.count
        let done = groups.completedToday.filter { !$0.isGenerated }.count
        let (title, spokenTitle) = dayTitles(now, calendar: calendar)

        if remaining > 0 {
            var detail: [String] = []
            if done > 0 { detail.append("已完成 \(done) 件") }
            if overdue > 0 { detail.append("逾期 \(overdue) 件") }
            return OverviewCard(title: title, spokenTitle: spokenTitle, headline: "还有 \(remaining) 件事",
                                number: remaining, unit: "件事还没做", detail: detail,
                                ring: Ring(done: done, total: done + remaining))
        }
        if done > 0 {
            return OverviewCard(title: title, spokenTitle: spokenTitle, headline: "今天的事都做完了", detail: ["已完成 \(done) 件"],
                                ring: Ring(done: done, total: done))
        }
        if !groups.tomorrow.isEmpty {
            return OverviewCard(title: title, spokenTitle: spokenTitle, headline: "今天没有安排", detail: ["明天 \(groups.tomorrow.count) 件"])
        }
        return OverviewCard(title: title, spokenTitle: spokenTitle, headline: "今天和明天都没有安排", detail: ["在下方输入框添加"])
    }

    /// Goals tab: this week's check-ins (week start from settings), goals in progress and
    /// how many of them reached their total. The week block shows no ring.
    public static func goals(
        openCount: Int, hasGoals: Bool, checkInDates: some Sequence<Date>,
        now: Date, firstWeekday: Int, calendar: Calendar = .current
    ) -> OverviewCard {
        guard openCount > 0 else {
            return OverviewCard(title: "本周", headline: hasGoals ? "没有进行中的目标" : "还没有目标", detail: ["从右上角新建一个"])
        }
        var week = calendar
        week.firstWeekday = firstWeekday
        let start = week.dateInterval(of: .weekOfYear, for: now)?.start ?? now
        let dates = Array(checkInDates)
        let count = dates.filter { $0 >= start && $0 <= now }.count
        let today = dates.filter { calendar.isDate($0, inSameDayAs: now) && $0 <= now }.count
        // The reached count is the block's status tag; the caption says what happened today.
        var detail = ["\(openCount) 个进行中"]
        if today > 0 { detail.append("今天打卡 \(today) 次") }
        return OverviewCard(title: "本周", headline: count > 0 ? "打卡 \(count) 次" : "本周还没打卡",
                            number: count > 0 ? count : nil, unit: "次打卡", detail: detail)
    }

    public static func inbox<T: TaskRecord>(_ tasks: some Sequence<T>) -> OverviewCard {
        let count = InboxQuery.openCount(tasks)
        guard count > 0 else {
            return OverviewCard(title: "收集箱", headline: "收集箱是空的", detail: ["在下方输入框添加"])
        }
        return OverviewCard(title: "收集箱", headline: "\(count) 件待整理", number: count, unit: "件待整理", detail: ["没有截止日期的任务都在这里"])
    }

    public enum DayKind: Sendable { case past, today, future }

    /// Calendar day block (unify EXPERIENCE.md). `title` is the day as "11月24日 星期二";
    /// `dueOpen` (open tasks due that day) only shows for today.
    public static func calendarDay(title: String, kind: DayKind, completed: Int, planned: Int, dueOpen: Int) -> OverviewCard {
        let shown = kind == .today ? "\(title) · 今天" : title
        let spokenTitle = kind == .today ? "\(title)，今天" : title
        switch kind {
        case .future:
            return planned > 0
                ? OverviewCard(title: shown, headline: "已安排 \(planned) 项", number: planned, unit: "项已安排", detail: ["做完的事会记在这里"])
                : OverviewCard(title: shown, headline: "这一天还没到", detail: [])
        case .today, .past:
            let headline = completed > 0
                ? "完成了 \(completed) 件事"
                : (kind == .today ? "今天还没有完成记录" : "这一天没有完成记录")
            let detail = dueOpen > 0 ? ["\(kind == .today ? "今天" : "当天")截止的还有 \(dueOpen) 项没做完"] : []
            return OverviewCard(title: shown, spokenTitle: spokenTitle, headline: headline,
                                number: completed > 0 ? completed : nil, unit: "件事完成了", detail: detail)
        }
    }

    /// Display and spoken forms of the date line.
    private static func dayTitles(_ date: Date, calendar: Calendar) -> (String, String) {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.dateFormat = "M月d日"
        let day = formatter.string(from: date)
        formatter.dateFormat = "EEE"
        let weekday = formatter.string(from: date)
        return ("\(day) · \(weekday)", "\(day) \(weekday)")
    }
}
