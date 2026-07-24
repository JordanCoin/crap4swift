import Foundation

/// A contiguous run of changed lines in the new version of a file, from a git diff.
public struct ChangedRange: Equatable, Sendable {
    public let file: String
    public let startLine: Int
    public let endLine: Int

    public init(file: String, startLine: Int, endLine: Int) {
        self.file = file
        self.startLine = startLine
        self.endLine = endLine
    }
}

public enum DiffScope {
    /// Parse a unified git diff (ideally `git diff --unified=0`) into the new-file
    /// line ranges that were added or modified. Deletions (`+++ /dev/null` or a hunk
    /// with a zero new-count) contribute no ranges — deleted code isn't in any
    /// current function.
    public static func changedRanges(fromUnifiedDiff diff: String) -> [ChangedRange] {
        var result: [ChangedRange] = []
        var currentFile: String?

        for rawLine in diff.split(separator: "\n", omittingEmptySubsequences: false) {
            let line = String(rawLine)
            if line.hasPrefix("+++ ") {
                currentFile = newFilePath(fromHeaderLine: line)
            } else if line.hasPrefix("@@"), let file = currentFile {
                if let range = newRange(fromHunkHeader: line) {
                    result.append(ChangedRange(file: file, startLine: range.start, endLine: range.end))
                }
            }
        }
        return result
    }

    /// Keep only entries whose function span overlaps a changed range in the same file.
    public static func filter(_ entries: [CrapEntry], toChanged changed: [ChangedRange]) -> [CrapEntry] {
        entries.filter { entry in
            changed.contains { range in
                pathsMatch(range.file, entry.function.file)
                    && range.startLine <= entry.function.endLine
                    && range.endLine >= entry.function.startLine
            }
        }
    }

    // MARK: - Parsing

    /// `+++ b/Sources/A.swift` → `Sources/A.swift`; `+++ /dev/null` → nil.
    static func newFilePath(fromHeaderLine line: String) -> String? {
        var path = String(line.dropFirst(4))
        // git may append a tab + timestamp on some configs; drop anything after a tab.
        if let tab = path.firstIndex(of: "\t") { path = String(path[..<tab]) }
        if path == "/dev/null" { return nil }
        if path.hasPrefix("b/") { path = String(path.dropFirst(2)) }
        return path
    }

    /// From `@@ -a,b +c,d @@ optional context` return the new-file range `c…c+d-1`.
    /// `d` defaults to 1 when omitted; `d == 0` (pure deletion) returns nil.
    static func newRange(fromHunkHeader header: String) -> (start: Int, end: Int)? {
        let parts = header.components(separatedBy: "@@")
        guard parts.count >= 2 else { return nil }
        let ranges = parts[1] // " -a,b +c,d "
        guard let plusIndex = ranges.firstIndex(of: "+") else { return nil }
        let token = ranges[ranges.index(after: plusIndex)...].prefix { $0.isNumber || $0 == "," }
        let numbers = token.split(separator: ",")
        guard let first = numbers.first, let start = Int(first) else { return nil }
        let count = numbers.count > 1 ? (Int(numbers[1]) ?? 1) : 1
        guard count > 0 else { return nil }
        return (start, start + count - 1)
    }
}
