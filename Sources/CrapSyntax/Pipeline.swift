import Foundation
import CrapCore

/// Ties the two language-specific halves to the pure core: analyze source for
/// complexity, join to coverage by line-range, apply the missing policy, score.
public enum Pipeline {
    /// Analyze already-loaded source + coverage. Pure and deterministic — the
    /// integration tests drive this directly with captured fixtures.
    public static func run(
        sources: [(file: String, text: String)],
        coverage: Coverage,
        missing: MissingPolicy
    ) -> [CrapEntry] {
        let functions = sources.flatMap { ComplexityProvider.analyze(source: $0.text, file: $0.file) }
        let merged = merge(functions: functions, coverage: coverage)
        return score(merged, missing: missing)
    }

    /// Analyze Swift files on disk against loaded coverage.
    public static func run(
        sourceFiles: [URL],
        coverage: Coverage,
        missing: MissingPolicy
    ) throws -> [CrapEntry] {
        let sources = try sourceFiles.map { url in
            (file: url.path, text: try String(contentsOf: url, encoding: .utf8))
        }
        return run(sources: sources, coverage: coverage, missing: missing)
    }
}
