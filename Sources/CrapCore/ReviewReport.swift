import Foundation

/// The structured PR-review context: each (changed) function with its CRAP risk and
/// SwiftLint violations, plus a summary. This is the artifact handed to a review
/// agent — objective, per-function risk it can reason about instead of judging a
/// raw diff blind. It's also a gate input (fail if any listed function is over).
public struct ReviewReport: Encodable, Equatable {
    public let base: String?
    public let threshold: Double
    public let summary: Summary
    public let functions: [Item]

    public struct Summary: Encodable, Equatable {
        public let count: Int
        public let overThreshold: Int
        public let worst: String?
    }

    public struct Item: Encodable, Equatable {
        public let file: String
        public let function: String
        public let startLine: Int
        public let endLine: Int
        public let complexity: Int
        public let coverage: Double?
        public let crap: Double?
        public let overThreshold: Bool
        public let lint: [Lint]
    }

    public struct Lint: Encodable, Equatable {
        public let rule: String
        public let severity: String
        public let line: Int
        public let reason: String
    }

    public static func build(
        entries: [CrapEntry],
        violations: [LintViolation],
        threshold: Double,
        base: String?
    ) -> ReviewReport {
        let items = entries.map { entry -> Item in
            let lint = lintViolations(for: entry.function, in: violations).map {
                Lint(rule: $0.rule, severity: $0.severity, line: $0.line, reason: $0.reason)
            }
            return Item(
                file: entry.function.file,
                function: entry.function.name,
                startLine: entry.function.startLine,
                endLine: entry.function.endLine,
                complexity: entry.function.complexity,
                coverage: entry.coverage,
                crap: entry.crap,
                overThreshold: (entry.crap ?? 0) > threshold,
                lint: lint
            )
        }
        let over = items.filter(\.overThreshold).count
        return ReviewReport(
            base: base,
            threshold: threshold,
            summary: Summary(count: items.count, overThreshold: over, worst: items.first?.function),
            functions: items
        )
    }

    public func jsonString() -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return (try? String(decoding: encoder.encode(self), as: UTF8.self)) ?? "{}"
    }
}
