import Foundation

/// Placement for the Ideas sticky-note wall: each item goes to the shortest column so the
/// columns end at about the same height. Items keep their order, which is also the reading
/// order, because the view lays them out from one list.
public enum MasonryRules {
    public struct Item: Equatable, Sendable {
        public let column: Int
        public let y: Double
    }

    public struct Placement: Equatable, Sendable {
        public let items: [Item]
        /// Height of the tallest column.
        public let height: Double
    }

    public static func place(heights: [Double], columns: Int, spacing: Double) -> Placement {
        var tops = Array(repeating: 0.0, count: max(columns, 1))
        var items: [Item] = []
        items.reserveCapacity(heights.count)
        for height in heights {
            // Ties go to the leftmost column.
            let column = tops.indices.min { tops[$0] < tops[$1] } ?? 0
            items.append(Item(column: column, y: tops[column]))
            tops[column] += height + spacing
        }
        let tallest = tops.max() ?? 0
        return Placement(items: items, height: items.isEmpty ? 0 : tallest - spacing)
    }
}
