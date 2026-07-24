import Testing
import Foundation
@testable import CrapCore

@Suite("Review report assembly")
struct ReviewReportTests {
    let risky = CrapEntry(
        function: FunctionCC(file: "Sources/A.swift", name: "risky", startLine: 1, endLine: 20, complexity: 15),
        coverage: 0.0, crap: 240
    )
    let safe = CrapEntry(
        function: FunctionCC(file: "Sources/A.swift", name: "safe", startLine: 30, endLine: 34, complexity: 2),
        coverage: 1.0, crap: 2
    )

    @Test("fuses CRAP with lint violations inside each function's span")
    func fusesLint() {
        let violations = [
            LintViolation(file: "Sources/A.swift", line: 5, rule: "cyclomatic_complexity", severity: "Warning", reason: "too complex"),
            LintViolation(file: "Sources/A.swift", line: 99, rule: "force_cast", severity: "Error", reason: "elsewhere"),
        ]
        let report = ReviewReport.build(entries: [risky, safe], violations: violations, threshold: 30, base: "main")
        #expect(report.summary.count == 2)
        #expect(report.summary.overThreshold == 1)
        #expect(report.summary.worst == "risky")

        let riskyItem = report.functions.first { $0.function == "risky" }
        #expect(riskyItem?.overThreshold == true)
        #expect(riskyItem?.lint.count == 1)            // line 5 inside [1,20]; line 99 excluded
        #expect(riskyItem?.lint.first?.rule == "cyclomatic_complexity")

        let safeItem = report.functions.first { $0.function == "safe" }
        #expect(safeItem?.overThreshold == false)
        #expect(safeItem?.lint.isEmpty == true)
    }

    @Test("emits valid JSON with the agent-facing keys")
    func jsonShape() throws {
        let report = ReviewReport.build(entries: [risky], violations: [], threshold: 30, base: "main")
        let data = Data(report.jsonString().utf8)
        let obj = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        #expect(obj["base"] as? String == "main")
        let summary = try #require(obj["summary"] as? [String: Any])
        #expect(summary["overThreshold"] as? Int == 1)
        let fns = try #require(obj["functions"] as? [[String: Any]])
        #expect(fns.first?["function"] as? String == "risky")
        #expect(fns.first?["crap"] as? Double == 240)
    }
}
