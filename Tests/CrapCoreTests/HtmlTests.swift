import Testing
@testable import CrapCore

@Suite("HTML dashboard")
struct HtmlTests {
    func report() -> ReviewReport {
        let e = CrapEntry(
            function: FunctionCC(file: "Sources/App/Pay.swift", name: "routeCheckout(…)", startLine: 5, endLine: 18, complexity: 11),
            coverage: 0.0, crap: 132
        )
        let v = [LintViolation(file: "Sources/App/Pay.swift", line: 6, rule: "force_cast", severity: "Error", reason: "Force casts should be avoided")]
        return ReviewReport.build(entries: [e], violations: v, threshold: 30, base: "main")
    }

    @Test("renders a self-contained HTML document with the function and its metrics")
    func rendersDocument() {
        let html = HtmlReport.render(report())
        #expect(html.hasPrefix("<!doctype html>"))
        #expect(html.contains("<style>"))          // inline CSS, no external assets
        #expect(html.contains("routeCheckout"))
        #expect(html.contains("132"))
        #expect(html.contains("force_cast"))       // lint chip present
        #expect(html.contains("over threshold 30"))
    }

    @Test("escapes HTML-significant characters to avoid breaking the page")
    func escapes() {
        let e = CrapEntry(
            function: FunctionCC(file: "A.swift", name: "f<T>(a:&b:)", startLine: 1, endLine: 2, complexity: 3),
            coverage: nil, crap: 3
        )
        let html = HtmlReport.render(ReviewReport.build(entries: [e], violations: [], threshold: 30, base: nil))
        #expect(html.contains("f&lt;T&gt;"))
        #expect(!html.contains("f<T>("))
    }
}
