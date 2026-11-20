import Foundation

/// Where an idea stands (docs/spec-ideas.md). Only pending ideas count as "待整理".
public enum IdeaStatus: String, CaseIterable, Sendable {
    case pending
    case kept
    case converted

    /// Unknown stored values read as pending so a bad value never hides an idea.
    public init(storedValue: String) {
        self = IdeaStatus(rawValue: storedValue) ?? .pending
    }
}

/// What the user can do with one idea, in the order the action sheet lists them.
public enum IdeaAction: Sendable {
    /// Turn it into an Inbox task.
    case convert
    /// Not a task, but worth keeping.
    case keep
    /// Back to pending ("改回待整理").
    case restore
    /// Soft delete; undone from the toast.
    case delete
}

/// The persistence-agnostic shape of an idea.
public protocol IdeaRecord: AnyObject {
    var text: String { get set }
    var createdAt: Date { get }
    var status: IdeaStatus { get set }
    /// Soft delete (ADR 0002). Deleted ideas are hidden and only recoverable via undo.
    var deletedAt: Date? { get set }
}

public enum IdeaRules {
    /// Rules look at the status only: a converted idea is never converted twice, and one
    /// moved back to pending may be converted again into a second task.
    public static func canConvert(_ status: IdeaStatus) -> Bool {
        status != .converted
    }

    public static func actions(for status: IdeaStatus) -> [IdeaAction] {
        switch status {
        case .pending: [.convert, .keep, .delete]
        case .kept: [.convert, .restore, .delete]
        case .converted: [.restore, .delete]
        }
    }

    /// The status after `action`, or nil when the action is not allowed from `status`
    /// (delete never changes the status).
    public static func status(after action: IdeaAction, from status: IdeaStatus) -> IdeaStatus? {
        switch (action, status) {
        case (.convert, .pending), (.convert, .kept): .converted
        case (.keep, .pending): .kept
        case (.restore, .kept), (.restore, .converted): .pending
        default: nil
        }
    }

    /// Pending ideas, newest first.
    public static func pending<I: IdeaRecord>(_ ideas: some Sequence<I>) -> [I] {
        visible(ideas).filter { $0.status == .pending }
    }

    /// Kept and converted ideas, newest first.
    public static func organized<I: IdeaRecord>(_ ideas: some Sequence<I>) -> [I] {
        visible(ideas).filter { $0.status != .pending }
    }

    public static func pendingCount(_ ideas: some Sequence<some IdeaRecord>) -> Int {
        ideas.filter { $0.deletedAt == nil && $0.status == .pending }.count
    }

    /// Ideas written today, whatever their status ("今天记了 3 条").
    public static func todayCount(_ ideas: some Sequence<some IdeaRecord>, now: Date, calendar: Calendar = .current) -> Int {
        ideas.filter { $0.deletedAt == nil && calendar.isDate($0.createdAt, inSameDayAs: now) }.count
    }

    /// "刚刚" within a minute, "10:24" today, "昨天", "11月3日", or with the year when it is
    /// not this year.
    public static func relativeTime(_ date: Date, now: Date, calendar: Calendar = .current) -> String {
        if now.timeIntervalSince(date) < 60 && date <= now { return "刚刚" }
        let c = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        if calendar.isDate(date, inSameDayAs: now) {
            return String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0)
        }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: now),
           calendar.isDate(date, inSameDayAs: yesterday) {
            return "昨天"
        }
        let monthDay = "\(c.month ?? 0)月\(c.day ?? 0)日"
        return c.year == calendar.component(.year, from: now) ? monthDay : "\(c.year ?? 0)年\(monthDay)"
    }

    /// Big line of the overview block.
    public static func overviewHeadline(pendingCount: Int) -> String {
        pendingCount > 0 ? "待整理 \(pendingCount) 条" : "脑子里很清爽"
    }

    /// Small line of the overview block.
    public static func overviewCaption(todayCount: Int) -> String {
        "今天记了 \(todayCount) 条"
    }

    /// The overview block as one VoiceOver element.
    public static func overviewSpoken(todayCount: Int, pendingCount: Int) -> String {
        "\(overviewCaption(todayCount: todayCount))，\(overviewHeadline(pendingCount: pendingCount))"
    }

    /// A note's VoiceOver value: when it was written, then its status unless pending
    /// ("今天 08:05", "11月18日，已转任务").
    public static func accessibilityValue(_ idea: some IdeaRecord, now: Date, calendar: Calendar = .current) -> String {
        var time = relativeTime(idea.createdAt, now: now, calendar: calendar)
        if time.contains(":") { time = "今天 \(time)" }
        switch idea.status {
        case .pending: return time
        case .kept: return "\(time)，已留存"
        case .converted: return "\(time)，已转任务"
        }
    }

    /// Where VoiceOver focus goes after the note `id` leaves the wall: the next note, else
    /// the previous one, else nil (the caller focuses the overview block).
    public static func neighbor<ID: Equatable>(of id: ID, in ids: [ID]) -> ID? {
        guard let index = ids.firstIndex(of: id) else { return nil }
        if index + 1 < ids.count { return ids[index + 1] }
        return index > 0 ? ids[index - 1] : nil
    }

    /// VoiceOver announcement after an idea is written down.
    public static func recordedAnnouncement(_ text: String) -> String {
        "已记下：\(text)"
    }

    private static func visible<I: IdeaRecord>(_ ideas: some Sequence<I>) -> [I] {
        ideas.filter { $0.deletedAt == nil }.sorted { $0.createdAt > $1.createdAt }
    }
}

extension IdeaRecord {
    /// Applies a status change; returns false and changes nothing when it is not allowed.
    @discardableResult
    public func apply(_ action: IdeaAction) -> Bool {
        guard let next = IdeaRules.status(after: action, from: status) else { return false }
        status = next
        return true
    }
}
