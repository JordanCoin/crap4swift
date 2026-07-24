import Testing
@testable import CrapCore

@Suite("Missing coverage policy & gate")
struct PolicyTests {
    let covered = MergedFunction(
        function: FunctionCC(file: "A.swift", name: "c", startLine: 1, endLine: 3, complexity: 10),
        coverage: 1.0
    )
    let missing = MergedFunction(
        function: FunctionCC(file: "A.swift", name: "m", startLine: 1, endLine: 3, complexity: 10),
        coverage: nil
    )

    @Test("pessimistic scores missing coverage as 0% covered")
    func pessimistic() {
        let entries = score([missing], missing: .pessimistic)
        #expect(entries.count == 1)
        #expect(entries[0].crap == 110.0)
        #expect(entries[0].coverage == nil) // measured value retained for display
    }

    @Test("optimistic scores missing coverage as fully covered")
    func optimistic() {
        let entries = score([missing], missing: .optimistic)
        #expect(entries[0].crap == 10.0)
    }

    @Test("skip drops functions with missing coverage")
    func skip() {
        #expect(score([missing], missing: .skip).isEmpty)
    }

    @Test("covered functions score identically regardless of policy")
    func coveredStable() {
        for policy in MissingPolicy.allCases {
            let e = score([covered], missing: policy)
            #expect(e.count == 1)
            #expect(e[0].crap == 10.0)
        }
    }

    @Test("results are sorted by CRAP descending")
    func sorted() {
        let low = MergedFunction(
            function: FunctionCC(file: "A", name: "low", startLine: 1, endLine: 2, complexity: 1),
            coverage: 1.0
        ) // crap 1
        let high = MergedFunction(
            function: FunctionCC(file: "A", name: "high", startLine: 1, endLine: 2, complexity: 10),
            coverage: 0.0
        ) // crap 110
        let e = score([low, high], missing: .pessimistic)
        #expect(e.map(\.function.name) == ["high", "low"])
    }

    @Test("gate trips when any entry exceeds the threshold")
    func gateExceeds() {
        let e = score([high(cc: 10, cov: 0.0)], missing: .pessimistic) // crap 110
        #expect(exceedsThreshold(e, threshold: 30) == true)
    }

    @Test("gate stays clean when all entries are under threshold")
    func gateClean() {
        let e = score([high(cc: 3, cov: 1.0)], missing: .pessimistic) // crap 3
        #expect(exceedsThreshold(e, threshold: 30) == false)
    }

    @Test("strict threshold 8 flags an untested cc3 function that 30 would pass")
    func strict() {
        let e = score([high(cc: 3, cov: 0.0)], missing: .pessimistic) // crap 12
        #expect(exceedsThreshold(e, threshold: 8) == true)
        #expect(exceedsThreshold(e, threshold: 30) == false)
    }

    private func high(cc: Int, cov: Double) -> MergedFunction {
        MergedFunction(
            function: FunctionCC(file: "A", name: "f", startLine: 1, endLine: 2, complexity: cc),
            coverage: cov
        )
    }
}
