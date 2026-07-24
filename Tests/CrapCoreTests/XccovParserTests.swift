import Testing
import Foundation
@testable import CrapCore

@Suite("xccov parser (validated against real xcresult)")
struct XccovParserTests {
    /// Captured from a real `xcrun xccov view --report --json` of the same package
    /// the llvm-cov fixture came from — so the two sources must agree.
    static let fixture = Data(#"""
    {"coveredLines":11,"executableLines":18,"lineCoverage":0.61,"targets":[{"name":"CovSampleTests","files":[{"name":"Calc.swift","path":"Sources/CovSample/Calc.swift","coveredLines":7,"executableLines":14,"lineCoverage":0.5,"functions":[{"name":"classify(_:)","lineNumber":1,"executableLines":9,"coveredLines":7,"executionCount":2,"lineCoverage":0.78},{"name":"untested(_:)","lineNumber":11,"executableLines":5,"coveredLines":0,"executionCount":0,"lineCoverage":0}]}]}]}
    """#.utf8)

    let classify = FunctionCC(file: "Sources/CovSample/Calc.swift", name: "classify", startLine: 1, endLine: 9, complexity: 3)
    let untested = FunctionCC(file: "Sources/CovSample/Calc.swift", name: "untested", startLine: 11, endLine: 15, complexity: 3)

    @Test("per-function fractions match xccov's reported coverage")
    func fractions() throws {
        let coverage = try XccovParser.parse(Self.fixture)
        #expect(coverageFraction(for: classify, in: coverage) == 7.0 / 9.0)
        #expect(coverageFraction(for: untested, in: coverage) == 0.0)
    }

    @Test("both coverage sources agree on the same run (interface equivalence)")
    func crossSourceEquivalence() throws {
        let viaXccov = try XccovParser.parse(Self.fixture)
        let viaLlvm = try LlvmCovParser.parse(LlvmCovParserTests.fixture)
        #expect(coverageFraction(for: classify, in: viaXccov) == coverageFraction(for: classify, in: viaLlvm.first))
        #expect(coverageFraction(for: untested, in: viaXccov) == coverageFraction(for: untested, in: viaLlvm.first))
    }

    /// Regression for the bug ground-truth validation caught on a real iOS app. xccov emits
    /// each closure as its own entry anchored inside a function's span, and its
    /// `lineNumber` is the first executable line, not the declaration. A function's
    /// coverage must come from its OWN (non-closure, outermost) entry — never a
    /// closure anchored in its span.
    @Test("closure entries in the span do not shadow the function's own entry")
    func closureDoesNotShadowFunction() throws {
        // `builder(for:)` spans [40,60]; xccov anchors it at 45 (first exec line),
        // 20 executable lines, 4 covered → 20% real coverage. A neighbor's closure
        // and the function's own closure are both anchored inside the span.
        let json = Data(#"""
        {"targets":[{"name":"T","files":[{"name":"V.swift","path":"V.swift","functions":[
          {"name":"implicit closure #1 in V.other.getter","lineNumber":41,"executableLines":1,"coveredLines":1,"executionCount":3,"lineCoverage":1.0},
          {"name":"V.builder(for:)","lineNumber":45,"executableLines":20,"coveredLines":4,"executionCount":0,"lineCoverage":0.2},
          {"name":"closure #1 in V.builder(for:)","lineNumber":52,"executableLines":3,"coveredLines":3,"executionCount":9,"lineCoverage":1.0}
        ]}]}]}
        """#.utf8)
        let coverage = try XccovParser.parse(json)
        let builder = FunctionCC(file: "V.swift", name: "builder", startLine: 40, endLine: 60, complexity: 12)
        // Must be the function's own entry (4/20 = 0.2), not the 100%-covered closures.
        #expect(coverageFraction(for: builder, in: coverage) == 0.2)
    }

    @Test("a function xccov never reports reads as missing, not a neighbor's coverage")
    func omittedFunctionIsMissing() throws {
        let json = Data(#"""
        {"targets":[{"name":"T","files":[{"name":"V.swift","path":"V.swift","functions":[
          {"name":"covered(_:)","lineNumber":1,"executableLines":10,"coveredLines":10,"executionCount":5,"lineCoverage":1.0}
        ]}]}]}
        """#.utf8)
        let coverage = try XccovParser.parse(json)
        let hidden = FunctionCC(file: "V.swift", name: "hiddenBuilder", startLine: 40, endLine: 60, complexity: 12)
        #expect(coverageFraction(for: hidden, in: coverage) == nil)
    }

    @Test("invalid JSON throws a decoding error, not a crash")
    func invalidJSON() {
        #expect(throws: CoverageError.self) {
            try XccovParser.parse(Data("{".utf8))
        }
    }
}
