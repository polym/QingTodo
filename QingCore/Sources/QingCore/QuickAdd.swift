import Foundation

public enum QuickAdd {
    /// Normalized task title for Quick Add input, or `nil` if nothing should be created.
    public static func title(from input: String) -> String? {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}
