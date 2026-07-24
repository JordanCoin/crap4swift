import Testing
import Foundation
@testable import CrapCore

@Suite("SwiftLint parse + per-function merge")
struct SwiftLintTests {
    /// Real `swiftlint lint --reporter json` shape (captured from 0.61.0).
    static let fixture = Data(#"""
    [
      {"character":18,"file":"/repo/Sources/Demo/Lib.swift","line":5,"reason":"Function should have complexity 10 or less","rule_id":"cyclomatic_complexity","severity":"Warning","type":"Cyclomatic Complexity"},
      {"character":9,"file":"/repo/Sources/Demo/Lib.swift","line":42,"reason":"Force casts should be avoided","rule_id":"force_cast","severity":"Error","type":"Force Cast"}
    ]
    """#.utf8)

    @Test("parses violations from real swiftlint json")
    func parse() throws {
        let violations = try SwiftLintParser.parse(Self.fixture)
        #expect(violations.count == 2)
        #expect(violations[0] == LintViolation(
            file: "/repo/Sources/Demo/Lib.swift", line: 5,
            rule: "cyclomatic_complexity", severity: "Warning",
            reason: "Function should have complexity 10 or less"
        ))
        #expect(violations[1].rule == "force_cast")
        #expect(violations[1].severity == "Error")
    }

    @Test("attaches only violations inside a function's span")
    func merge() throws {
        let violations = try SwiftLintParser.parse(Self.fixture)
        let fn = FunctionCC(file: "Sources/Demo/Lib.swift", name: "f", startLine: 1, endLine: 10, complexity: 12)
        let hits = lintViolations(for: fn, in: violations)
        #expect(hits.count == 1)                      // line 5 in span; line 42 excluded
        #expect(hits.first?.rule == "cyclomatic_complexity")
    }

    @Test("empty array parses to no violations")
    func empty() throws {
        #expect(try SwiftLintParser.parse(Data("[]".utf8)).isEmpty)
    }

    @Test("malformed json throws, not crashes")
    func malformed() {
        #expect(throws: CoverageError.self) { try SwiftLintParser.parse(Data("nope".utf8)) }
    }
}
