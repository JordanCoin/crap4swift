import Testing
@testable import CrapCore

@Suite("CRAP score formula")
struct ScoreTests {
    @Test("fully covered trivial function scores its complexity")
    func fullyCoveredTrivial() {
        #expect(crap(complexity: 1, coverage: 1.0) == 1.0)
    }

    @Test("at full coverage CRAP equals cyclomatic complexity")
    func fullyCovered() {
        #expect(crap(complexity: 10, coverage: 1.0) == 10.0)
    }

    @Test("untested complex function is heavily penalized (cc² + cc)")
    func untested() {
        #expect(crap(complexity: 10, coverage: 0.0) == 110.0)
    }

    @Test("canonical threshold boundary: cc5 untested scores exactly 30")
    func boundary() {
        #expect(crap(complexity: 5, coverage: 0.0) == 30.0)
    }

    @Test("partial coverage: cc2 at 50% = 4·0.125 + 2 = 2.5")
    func partial() {
        #expect(crap(complexity: 2, coverage: 0.5) == 2.5)
    }

    @Test("coverage is clamped to [0,1]")
    func clamp() {
        #expect(crap(complexity: 3, coverage: 1.5) == 3.0)
        #expect(crap(complexity: 3, coverage: -0.5) == crap(complexity: 3, coverage: 0.0))
    }
}
