import Testing
import Foundation
@testable import CrapCore

@Suite("llvm-cov parser (validated against real export)")
struct LlvmCovParserTests {
    /// Captured from a real `llvm-cov export` of a two-function file. LLVM's own
    /// summary for this file is lines {count: 14, covered: 7} — our reconstruction
    /// must reproduce those totals exactly.
    static let fixture = Data(#"""
    {"type":"llvm.coverage.json.export","version":"3.0.1","data":[{"files":[{"filename":"Sources/CovSample/Calc.swift","segments":[[1,42,2,true,true,false],[2,8,2,true,true,false],[2,13,2,true,false,false],[2,14,1,true,true,false],[4,6,2,true,false,false],[4,15,1,true,true,false],[4,21,2,true,false,false],[4,22,1,true,true,false],[6,6,2,true,false,false],[6,12,0,true,true,false],[8,6,2,true,false,false],[9,2,0,false,false,false],[11,39,0,true,true,false],[12,8,0,true,true,false],[12,14,0,true,false,false],[12,15,0,true,true,false],[12,31,0,true,true,false],[13,8,0,true,true,false],[13,13,0,true,false,false],[13,14,0,true,true,false],[13,30,0,true,true,false],[14,13,0,true,false,false],[15,2,0,false,false,false]],"summary":{"lines":{"count":14,"covered":7,"percent":50}}}]}]}
    """#.utf8)

    @Test("reconstructed line coverage matches llvm-cov's own summary (14 mapped, 7 covered)")
    func matchesSummary() throws {
        let files = try LlvmCovParser.parse(Self.fixture)
        let file = try #require(files.first)
        #expect(file.file == "Sources/CovSample/Calc.swift")
        #expect(file.lines.count == 14)                              // mapped/executable lines
        #expect(file.lines.filter(\.executed).count == 7)           // covered lines
    }

    @Test("a fully-untested function reads as 0% coverage")
    func untestedFunctionIsZero() throws {
        let files = try LlvmCovParser.parse(Self.fixture)
        let untested = FunctionCC(file: "Sources/CovSample/Calc.swift", name: "untested", startLine: 11, endLine: 15, complexity: 3)
        #expect(coverageFraction(for: untested, in: files.first) == 0.0)
    }

    @Test("a partially-tested function reads as strictly between 0 and 1")
    func partialFunctionInBetween() throws {
        let files = try LlvmCovParser.parse(Self.fixture)
        let classify = FunctionCC(file: "Sources/CovSample/Calc.swift", name: "classify", startLine: 1, endLine: 9, complexity: 3)
        let fraction = try #require(coverageFraction(for: classify, in: files.first))
        #expect(fraction > 0.0)
        #expect(fraction < 1.0)
    }

    @Test("invalid JSON throws a decoding error, not a crash")
    func invalidJSON() {
        #expect(throws: CoverageError.self) {
            try LlvmCovParser.parse(Data("not json".utf8))
        }
    }
}
