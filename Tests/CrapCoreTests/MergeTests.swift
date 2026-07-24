import Testing
@testable import CrapCore

@Suite("Merge: line-range join")
struct MergeTests {
    let fn = FunctionCC(file: "A.swift", name: "foo", startLine: 10, endLine: 20, complexity: 4)

    @Test("coverage fraction counts only measured lines within the span")
    func fraction() {
        let fc = FileCoverage(file: "A.swift", lines: [
            LineCoverage(line: 10, executed: true),
            LineCoverage(line: 15, executed: true),
            LineCoverage(line: 18, executed: false),
            LineCoverage(line: 25, executed: true), // outside span → ignored
        ])
        #expect(coverageFraction(for: fn, in: fc) == 2.0 / 3.0)
    }

    @Test("no overlapping measured lines yields nil (missing)")
    func missing() {
        let fc = FileCoverage(file: "A.swift", lines: [LineCoverage(line: 100, executed: true)])
        #expect(coverageFraction(for: fn, in: fc) == nil)
    }

    @Test("nil file coverage yields nil")
    func nilFile() {
        #expect(coverageFraction(for: fn, in: nil) == nil)
    }

    @Test("merge pairs a function to coverage in the same file")
    func mergePairs() {
        let cov = [FileCoverage(file: "A.swift", lines: [LineCoverage(line: 12, executed: true)])]
        let merged = merge(functions: [fn], coverage: cov)
        #expect(merged.count == 1)
        #expect(merged[0].coverage == 1.0)
    }

    @Test("path matching tolerates absolute vs repo-relative paths")
    func suffixMatch() {
        let f = FunctionCC(file: "Sources/App/A.swift", name: "foo", startLine: 1, endLine: 5, complexity: 1)
        let cov = [FileCoverage(file: "/abs/repo/Sources/App/A.swift", lines: [LineCoverage(line: 2, executed: true)])]
        let merged = merge(functions: [f], coverage: cov)
        #expect(merged[0].coverage == 1.0)
    }

    @Test("suffix match does not confuse similarly-named directories")
    func noFalseSuffix() {
        #expect(pathsMatch("/foo/bar.swift", "oofoo/bar.swift") == false)
        #expect(pathsMatch("a/b/c.swift", "x/b/c.swift") == false)
        #expect(pathsMatch("Sources/A.swift", "/repo/Sources/A.swift") == true)
    }
}
