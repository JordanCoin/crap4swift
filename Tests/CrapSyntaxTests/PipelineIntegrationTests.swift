import Testing
import Foundation
@testable import CrapSyntax
import CrapCore

/// End-to-end: real Swift source + real captured llvm-cov coverage → CRAP entries.
/// `classify` and `untested` have identical complexity (3); only coverage differs —
/// so this proves CRAP does its job of separating risk by test coverage.
@Suite("Pipeline integration (real source + real coverage)")
struct PipelineIntegrationTests {
    static let calcSource = """
    public func classify(_ n: Int) -> String {
        if n < 0 {
            return "neg"
        } else if n == 0 {
            return "zero"
        } else {
            return "pos"
        }
    }

    public func untested(_ n: Int) -> Int {
        if n > 10 { return n * 2 }
        if n > 5 { return n + 1 }
        return n
    }
    """

    /// Same real llvm-cov export used in the parser unit tests.
    static let llvmFixture = Data(#"""
    {"type":"llvm.coverage.json.export","version":"3.0.1","data":[{"files":[{"filename":"Sources/CovSample/Calc.swift","segments":[[1,42,2,true,true,false],[2,8,2,true,true,false],[2,13,2,true,false,false],[2,14,1,true,true,false],[4,6,2,true,false,false],[4,15,1,true,true,false],[4,21,2,true,false,false],[4,22,1,true,true,false],[6,6,2,true,false,false],[6,12,0,true,true,false],[8,6,2,true,false,false],[9,2,0,false,false,false],[11,39,0,true,true,false],[12,8,0,true,true,false],[12,14,0,true,false,false],[12,15,0,true,true,false],[12,31,0,true,true,false],[13,8,0,true,true,false],[13,13,0,true,false,false],[13,14,0,true,true,false],[13,30,0,true,true,false],[14,13,0,true,false,false],[15,2,0,false,false,false]],"summary":{"lines":{"count":14,"covered":7,"percent":50}}}]}]}
    """#.utf8)

    @Test("identical complexity, opposite risk — untested ranks first")
    func endToEnd() throws {
        let coverage = try LlvmCovParser.parseCoverage(Self.llvmFixture)
        let entries = Pipeline.run(
            sources: [(file: "Sources/CovSample/Calc.swift", text: Self.calcSource)],
            coverage: coverage,
            missing: .pessimistic
        )

        #expect(entries.count == 2)
        let untested = try #require(entries.first { $0.function.name.hasPrefix("untested") })
        let classify = try #require(entries.first { $0.function.name.hasPrefix("classify") })

        // Both functions have cyclomatic complexity 3 (each has two decision points).
        #expect(untested.function.complexity == 3)
        #expect(classify.function.complexity == 3)

        // Untested (coverage 0) scores 3² + 3 = 12; well-covered classify scores ~3.1.
        #expect(untested.crap == 12.0)
        #expect((classify.crap ?? 0) > 3.0)
        #expect((classify.crap ?? 0) < 4.0)

        // Sorted descending: the untested function is the headline risk.
        #expect(entries.first?.function.name.hasPrefix("untested") == true)
    }
}
