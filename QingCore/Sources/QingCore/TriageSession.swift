import Foundation

/// One round of triage mode (ideas EXPERIENCE.md, Component Patterns "整理模式"): a fixed
/// queue of pending ideas shown one card at a time, and a stack of what was done so each
/// step can be undone in turn. Lives in memory only; leaving triage drops it.
public struct TriageSession<ID: Hashable & Sendable>: Sendable {
    public enum Outcome: Sendable, Equatable {
        case keep, convert, delete

        /// Toast and VoiceOver message after a card is handled.
        public var message: String {
            switch self {
            case .keep: "已留着"
            case .convert: "已转入收集箱"
            case .delete: "已删除"
            }
        }
    }

    public struct Step: Sendable, Equatable {
        public let id: ID
        public let outcome: Outcome
    }

    public let queue: [ID]
    public private(set) var steps: [Step] = []

    public init(queue: [ID]) {
        self.queue = queue
    }

    public var current: ID? { steps.count < queue.count ? queue[steps.count] : nil }
    public var isFinished: Bool { current == nil }
    public var canUndo: Bool { !steps.isEmpty }

    /// "2 / 5" in the top bar; stays at the last card once finished.
    public var progressText: String { "\(min(steps.count + 1, queue.count)) / \(queue.count)" }
    public var progress: Double { queue.isEmpty ? 1 : Double(steps.count) / Double(queue.count) }
    /// VoiceOver value of the current card.
    public var cardValue: String { "第 \(min(steps.count + 1, queue.count)) 条，共 \(queue.count) 条" }

    /// Records `outcome` for the current card. Ignored, returning false, when `id` is not the
    /// current card, so a tap that lands while a card flies out cannot handle the next one.
    @discardableResult
    public mutating func record(_ outcome: Outcome, for id: ID) -> Bool {
        guard id == current else { return false }
        steps.append(Step(id: id, outcome: outcome))
        return true
    }

    /// Takes back the latest step; its card becomes current again.
    @discardableResult
    public mutating func undoLast() -> Step? {
        steps.popLast()
    }

    /// End page line: "转入 2 条 · 留着 2 条 · 删除 1 条".
    public var summary: String {
        let count = { (o: Outcome) in steps.filter { $0.outcome == o }.count }
        return "转入 \(count(.convert)) 条 · 留着 \(count(.keep)) 条 · 删除 \(count(.delete)) 条"
    }
}

extension IdeaRules {
    /// The ideas a triage round goes through: pending ones, oldest first.
    public static func triageQueue<I: IdeaRecord>(_ ideas: some Sequence<I>) -> [I] {
        pending(ideas).reversed()
    }
}
