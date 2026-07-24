import Foundation

/// Parses `llvm-cov export -format=text` JSON (the output of
/// `swift test --enable-code-coverage`) into normalized per-line `FileCoverage`.
///
/// llvm-cov emits *segments*, not lines. A segment marks a column where the
/// active region changes: `[line, col, count, hasCount, isRegionEntry, isGapRegion]`.
/// Reconstructing per-line execution requires propagating the "wrapped" segment
/// (the region active entering a line) across lines with no segment of their own.
/// This mirrors LLVM's own `LineCoverageStats`, so our mapped/covered counts match
/// llvm-cov's `summary.lines`.
public enum LlvmCovParser {
    public static func parse(_ data: Data) throws -> [FileCoverage] {
        let root: Export
        do {
            root = try JSONDecoder().decode(Export.self, from: data)
        } catch {
            throw CoverageError.decodingFailed("\(error)")
        }
        guard let export = root.data.first else { return [] }
        return export.files.map { file in
            FileCoverage(file: file.filename, lines: lineCoverage(from: file.segments))
        }
    }

    /// Parse directly into the unified `Coverage` shape.
    public static func parseCoverage(_ data: Data) throws -> Coverage {
        .lines(try parse(data))
    }

    /// Reconstruct per-line executability + execution from ordered segments.
    static func lineCoverage(from segments: [Segment]) -> [LineCoverage] {
        guard !segments.isEmpty else { return [] }
        let sorted = segments.sorted { ($0.line, $0.col) < ($1.line, $1.col) }
        let minLine = sorted.first!.line
        let maxLine = sorted.last!.line

        var result: [LineCoverage] = []
        var index = 0
        var wrapped: Segment?

        for line in minLine...maxLine {
            var lineSegments: [Segment] = []
            while index < sorted.count, sorted[index].line == line {
                lineSegments.append(sorted[index])
                index += 1
            }
            if let count = executionCount(line: lineSegments, wrapped: wrapped) {
                result.append(LineCoverage(line: line, executed: count > 0))
            }
            if let last = lineSegments.last {
                wrapped = last
            }
        }
        return result
    }

    /// LLVM's line stat: returns the line's execution count if the line is *mapped*
    /// (executable), else nil (line has no coverage region — e.g. blank/comment).
    private static func executionCount(line lineSegments: [Segment], wrapped: Segment?) -> Int? {
        func isStartOfRegion(_ s: Segment) -> Bool { !s.isGapRegion && s.hasCount && s.isRegionEntry }

        let regionStarts = lineSegments.filter(isStartOfRegion)
        let startOfSkipped = lineSegments.first.map { !$0.hasCount && $0.isRegionEntry } ?? false
        let mapped = !startOfSkipped && ((wrapped?.hasCount ?? false) || !regionStarts.isEmpty)
        guard mapped else { return nil }

        if regionStarts.isEmpty {
            // No region starts here: the line runs at the enclosing region's count.
            // That count can arrive either via the wrapped segment or via a
            // non-entry segment on this line (e.g. a closing brace resuming the
            // parent region). Take whichever is higher.
            let wrappedCount = (wrapped?.hasCount ?? false) ? (wrapped?.count ?? 0) : 0
            let continuationCount = lineSegments
                .filter { $0.hasCount && !$0.isGapRegion }
                .map(\.count)
                .max() ?? 0
            return max(wrappedCount, continuationCount)
        }
        // Line is executed if any region starting on it ran.
        return regionStarts.map(\.count).max() ?? 0
    }
}

// MARK: - llvm-cov JSON shapes

extension LlvmCovParser {
    struct Export: Decodable {
        let data: [ExportData]
    }

    struct ExportData: Decodable {
        let files: [File]
    }

    struct File: Decodable {
        let filename: String
        let segments: [Segment]
    }

    /// A heterogeneous JSON array `[line, col, count, hasCount, isRegionEntry, isGapRegion]`.
    struct Segment: Decodable {
        let line: Int
        let col: Int
        let count: Int
        let hasCount: Bool
        let isRegionEntry: Bool
        let isGapRegion: Bool

        init(from decoder: Decoder) throws {
            var container = try decoder.unkeyedContainer()
            line = try container.decode(Int.self)
            col = try container.decode(Int.self)
            count = try container.decode(Int.self)
            hasCount = try container.decode(Bool.self)
            isRegionEntry = try container.decode(Bool.self)
            isGapRegion = try container.decode(Bool.self)
        }
    }
}
