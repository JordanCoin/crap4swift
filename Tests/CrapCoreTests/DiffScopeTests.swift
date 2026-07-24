import Testing
@testable import CrapCore

@Suite("Diff scoping: parse git diff → changed ranges")
struct DiffScopeTests {
    static let diff = """
    diff --git a/Sources/App/A.swift b/Sources/App/A.swift
    index 111..222 100644
    --- a/Sources/App/A.swift
    +++ b/Sources/App/A.swift
    @@ -10,0 +11,3 @@ func existing()
    +new line
    +new line
    +new line
    @@ -40,2 +43,1 @@ func other()
    +changed
    diff --git a/Sources/App/B.swift b/Sources/App/B.swift
    --- a/Sources/App/B.swift
    +++ b/Sources/App/B.swift
    @@ -5 +5 @@
    +one line changed
    """

    @Test("extracts new-file ranges per file")
    func ranges() {
        let ranges = DiffScope.changedRanges(fromUnifiedDiff: Self.diff)
        #expect(ranges.contains(ChangedRange(file: "Sources/App/A.swift", startLine: 11, endLine: 13)))
        #expect(ranges.contains(ChangedRange(file: "Sources/App/A.swift", startLine: 43, endLine: 43)))
        #expect(ranges.contains(ChangedRange(file: "Sources/App/B.swift", startLine: 5, endLine: 5)))
        #expect(ranges.count == 3)
    }

    @Test("pure deletion (+dev/null) contributes no ranges")
    func deletion() {
        let d = """
        diff --git a/Old.swift b/Old.swift
        --- a/Old.swift
        +++ /dev/null
        @@ -1,5 +0,0 @@
        """
        #expect(DiffScope.changedRanges(fromUnifiedDiff: d).isEmpty)
    }

    @Test("zero new-count hunk contributes no range")
    func zeroCount() {
        #expect(DiffScope.newRange(fromHunkHeader: "@@ -10,3 +12,0 @@") == nil)
    }

    @Test("single-line hunk without a comma is a 1-line range")
    func singleLine() {
        let r = DiffScope.newRange(fromHunkHeader: "@@ -5 +8 @@")
        #expect(r?.start == 8)
        #expect(r?.end == 8)
    }

    @Test("filters entries to those overlapping a changed range")
    func filtering() {
        let touched = CrapEntry(
            function: FunctionCC(file: "Sources/App/A.swift", name: "touched", startLine: 10, endLine: 15, complexity: 5),
            coverage: 0.0, crap: 30
        )
        let untouched = CrapEntry(
            function: FunctionCC(file: "Sources/App/A.swift", name: "untouched", startLine: 60, endLine: 80, complexity: 9),
            coverage: 0.0, crap: 90
        )
        let changed = [ChangedRange(file: "Sources/App/A.swift", startLine: 11, endLine: 13)]
        let kept = DiffScope.filter([touched, untouched], toChanged: changed)
        #expect(kept.map(\.function.name) == ["touched"])
    }

    @Test("path matching tolerates absolute function paths vs repo-relative diff paths")
    func pathTolerance() {
        let entry = CrapEntry(
            function: FunctionCC(file: "/abs/repo/Sources/App/A.swift", name: "f", startLine: 11, endLine: 12, complexity: 3),
            coverage: nil, crap: 3
        )
        let changed = [ChangedRange(file: "Sources/App/A.swift", startLine: 11, endLine: 11)]
        #expect(DiffScope.filter([entry], toChanged: changed).count == 1)
    }
}
