import Testing
@testable import CrapSyntax
import CrapCore

@Suite("Cyclomatic complexity visitor")
struct ComplexityTests {
    /// Complexity of the single function in `source`.
    private func cc(_ source: String) -> Int {
        let functions = ComplexityProvider.analyze(source: source, file: "T.swift")
        return functions.first?.complexity ?? -1
    }

    @Test("counting rules per decision point", arguments: [
        ("empty function is complexity 1",      "func f() {}",                                              1),
        ("a single if adds one",                "func f() { if a {} }",                                     2),
        ("else-if adds another",                "func f() { if a {} else if b {} }",                        3),
        ("plain else does not add",             "func f() { if a {} else {} }",                             2),
        ("guard adds one",                      "func f() { guard a else { return } }",                     2),
        ("for adds one",                        "func f() { for _ in x {} }",                               2),
        ("while adds one",                      "func f() { while a {} }",                                  2),
        ("repeat adds one",                     "func f() { repeat {} while a }",                           2),
        ("each non-default case adds one",      "func f() { switch a { case 1: break; case 2: break; default: break } }", 3),
        ("catch adds one",                      "func f() { do { try g() } catch {} }",                     2),
        ("&& and || each add one",              "func f() { let z = a && b || c }",                         3),
        ("nil-coalescing does not add (SwiftLint-compatible)", "func f(a: Int?) { let z = a ?? 0 }",        1),
        ("ternary does not add (SwiftLint-compatible)",        "func f() { let z = a ? b : c }",            1),
    ])
    func rule(name: String, source: String, expected: Int) {
        #expect(cc(source) == expected, "\(name)")
    }

    @Test("nested function is a separate entry; outer excludes its complexity")
    func nestedFunctionsSeparate() {
        let source = """
        func outer() {
            if a {}
            func inner() {
                if b {}
                if c {}
            }
        }
        """
        let functions = ComplexityProvider.analyze(source: source, file: "T.swift")
        #expect(functions.count == 2)
        let outer = functions.first { $0.name.hasPrefix("outer") }
        let inner = functions.first { $0.name.hasPrefix("inner") }
        #expect(outer?.complexity == 2) // its own `if` only
        #expect(inner?.complexity == 3) // two `if`s
    }

    @Test("branches inside a closure count toward the enclosing function")
    func closureCountsTowardEnclosing() {
        let source = """
        func f() {
            items.forEach { x in
                if x > 0 {}
            }
        }
        """
        let functions = ComplexityProvider.analyze(source: source, file: "T.swift")
        #expect(functions.count == 1)
        #expect(functions.first?.complexity == 2)
    }

    @Test("initializers are measured too")
    func initializers() {
        let source = """
        struct S {
            init(a: Bool) {
                if a {}
            }
        }
        """
        let functions = ComplexityProvider.analyze(source: source, file: "T.swift")
        #expect(functions.count == 1)
        #expect(functions.first?.name.hasPrefix("init") == true)
        #expect(functions.first?.complexity == 2)
    }

    @Test("source span is captured for later coverage merge")
    func spanCaptured() {
        let source = "func f() {\n    if a {}\n}\n"
        let f = ComplexityProvider.analyze(source: source, file: "T.swift").first
        #expect(f?.startLine == 1)
        #expect(f?.endLine == 3)
    }
}
