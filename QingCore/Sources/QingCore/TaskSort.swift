import Foundation

/// Sort modes offered in a list's "More" menu. Manual order breaks every tie.
public enum TaskSort: String, CaseIterable, Sendable {
    case manual
    case dueDate
    case priority
    case title

    /// Maps a persisted value, treating unknown values as `.manual`.
    public init(storedValue: String) {
        self = TaskSort(rawValue: storedValue) ?? .manual
    }

    public func sorted<T: TaskRecord>(_ tasks: [T]) -> [T] {
        tasks.sorted { a, b in
            switch self {
            case .manual:
                break
            case .dueDate:
                switch (a.dueDate, b.dueDate) {
                case let (x?, y?) where x != y: return x < y
                case (_?, nil): return true
                case (nil, _?): return false
                default: break
                }
            case .priority:
                if a.priority != b.priority { return a.priority > b.priority }
            case .title:
                let order = a.title.localizedStandardCompare(b.title)
                if order != .orderedSame { return order == .orderedAscending }
            }
            return a.sortOrder < b.sortOrder
        }
    }
}
