/// Coverage fraction of a function: executed measured-lines within its span
/// divided by total measured-lines within its span. `nil` when no coverage
/// data overlaps the span (the "missing" case).
public func coverageFraction(for function: FunctionCC, in file: FileCoverage?) -> Double? {
    guard let file else { return nil }
    let inSpan = file.lines.filter { $0.line >= function.startLine && $0.line <= function.endLine }
    guard !inSpan.isEmpty else { return nil }
    let executed = inSpan.reduce(0) { $0 + ($1.executed ? 1 : 0) }
    return Double(executed) / Double(inSpan.count)
}

/// Join complexity functions to coverage by `(file, line-range)`, never by symbol name.
/// The data sources (SwiftSyntax, llvm-cov, xccov) share no stable symbol key,
/// but all agree on file path and line numbers.
public func merge(functions: [FunctionCC], coverage: Coverage) -> [MergedFunction] {
    switch coverage {
    case .lines(let files):
        return merge(functions: functions, coverage: files)
    case .functions(let functionCoverage):
        return functions.map { function in
            MergedFunction(function: function, coverage: coverageFraction(for: function, in: functionCoverage))
        }
    }
}

/// Per-line join: a function's coverage is executed/measured lines within its span.
public func merge(functions: [FunctionCC], coverage: [FileCoverage]) -> [MergedFunction] {
    functions.map { function in
        let file = coverage.first { pathsMatch($0.file, function.file) }
        return MergedFunction(function: function, coverage: coverageFraction(for: function, in: file))
    }
}

/// Per-function join. xccov splits a function into its own entry plus one entry
/// per closure, all anchored inside the function's span; the function's own entry
/// is the outermost non-closure one. So among non-closure entries whose anchor
/// falls in `[startLine, endLine]`, take the one with the smallest anchor. `nil`
/// (missing) when none — so a function xccov never reported is not silently
/// credited a neighbor's coverage.
public func coverageFraction(for function: FunctionCC, in coverage: [FunctionCoverage]) -> Double? {
    let candidates = coverage.filter {
        !$0.isClosure
            && $0.executableLines > 0
            && $0.anchorLine >= function.startLine
            && $0.anchorLine <= function.endLine
            && pathsMatch($0.file, function.file)
    }
    guard let match = candidates.min(by: { $0.anchorLine < $1.anchorLine }) else { return nil }
    return Double(match.coveredLines) / Double(match.executableLines)
}

/// Path-suffix match: two paths refer to the same file if the shorter is a
/// component-wise suffix of the longer. Prevents `/foo/bar.swift` matching
/// `oofoo/bar.swift` (which a naive `hasSuffix` string check would allow).
func pathsMatch(_ a: String, _ b: String) -> Bool {
    if a == b { return true }
    let componentsA = a.split(separator: "/", omittingEmptySubsequences: true).map(String.init)
    let componentsB = b.split(separator: "/", omittingEmptySubsequences: true).map(String.init)
    let n = min(componentsA.count, componentsB.count)
    guard n > 0 else { return false }
    return Array(componentsA.suffix(n)) == Array(componentsB.suffix(n))
}
