import Testing
import Foundation
@testable import CrapCore

@Suite("Baseline / delta regression")
struct DeltaTests {
    /// A prior `--format json` report.
    static let baselineJSON = Data(#"""
    {"threshold":30,"count":2,"overThreshold":0,"functions":[
      {"file":"/old/machine/Sources/App/A.swift","function":"stable","startLine":1,"endLine":5,"complexity":4,"coverage":1.0,"crap":4},
      {"file":"/old/machine/Sources/App/A.swift","function":"worsened","startLine":10,"endLine":20,"complexity":6,"coverage":1.0,"crap":6}
    ]}
    """#.utf8)

    func entry(_ name: String, crap: Double, file: String = "/new/box/Sources/App/A.swift") -> CrapEntry {
        CrapEntry(function: FunctionCC(file: file, name: name, startLine: 1, endLine: 9, complexity: 6), coverage: 0, crap: crap)
    }

    @Test("parses baseline keyed by path-tail + function name (machine-independent)")
    func parseBaseline() throws {
        let map = try Baseline.parse(Self.baselineJSON)
        #expect(map[Baseline.key(file: "/any/Sources/App/A.swift", function: "stable")] == 4)
        #expect(map.count == 2)
    }

    @Test("flags a function whose CRAP rose vs baseline")
    func regression() throws {
        let baseline = try Baseline.parse(Self.baselineJSON)
        let report = DeltaReport.build(
            current: [entry("stable", crap: 4), entry("worsened", crap: 42)],
            baseline: baseline
        )
        #expect(report.hasRegression == true)
        #expect(report.regressions.map(\.function.name) == ["worsened"])
        let worsened = report.items.first { $0.function.name == "worsened" }
        #expect(worsened?.delta == 36)          // 42 - 6
        #expect(worsened?.baselineCrap == 6)
    }

    @Test("unchanged and improved functions are not regressions")
    func noRegression() throws {
        let baseline = try Baseline.parse(Self.baselineJSON)
        let report = DeltaReport.build(
            current: [entry("stable", crap: 4), entry("worsened", crap: 3)], // worsened improved 6→3
            baseline: baseline
        )
        #expect(report.hasRegression == false)
    }

    @Test("a new function (absent from baseline) is not a regression")
    func newFunction() throws {
        let baseline = try Baseline.parse(Self.baselineJSON)
        let report = DeltaReport.build(current: [entry("brandNew", crap: 100)], baseline: baseline)
        #expect(report.hasRegression == false)
        #expect(report.items.first?.delta == nil)
    }
}
