import Foundation

/// A SwiftLint violation, normalized from `swiftlint lint --reporter json`.
public struct LintViolation: Equatable, Sendable {
    public let file: String
    public let line: Int
    public let rule: String
    public let severity: String
    public let reason: String

    public init(file: String, line: Int, rule: String, severity: String, reason: String) {
        self.file = file
        self.line = line
        self.rule = rule
        self.severity = severity
        self.reason = reason
    }
}

public enum SwiftLintParser {
    public static func parse(_ data: Data) throws -> [LintViolation] {
        let rows: [Row]
        do {
            rows = try JSONDecoder().decode([Row].self, from: data)
        } catch {
            throw CoverageError.decodingFailed("swiftlint json: \(error)")
        }
        return rows.map {
            LintViolation(file: $0.file, line: $0.line, rule: $0.rule_id, severity: $0.severity, reason: $0.reason)
        }
    }

    private struct Row: Decodable {
        let file: String
        let line: Int
        let rule_id: String
        let severity: String
        let reason: String
    }
}

/// Violations that fall inside a function's line span (same file).
public func lintViolations(for function: FunctionCC, in violations: [LintViolation]) -> [LintViolation] {
    violations.filter {
        pathsMatch($0.file, function.file)
            && $0.line >= function.startLine
            && $0.line <= function.endLine
    }
}
