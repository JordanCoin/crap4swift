/// A function with its cyclomatic complexity and source span.
/// Produced by the complexity provider (SwiftSyntax visitor).
public struct FunctionCC: Equatable, Sendable {
    public var file: String
    public var name: String
    public var startLine: Int
    public var endLine: Int
    public var complexity: Int

    public init(file: String, name: String, startLine: Int, endLine: Int, complexity: Int) {
        self.file = file
        self.name = name
        self.startLine = startLine
        self.endLine = endLine
        self.complexity = complexity
    }
}

/// Executability of a single source line, normalized from any coverage source.
public struct LineCoverage: Equatable, Sendable {
    public var line: Int
    public var executed: Bool

    public init(line: Int, executed: Bool) {
        self.line = line
        self.executed = executed
    }
}

/// Per-file line coverage — the common shape both llvm-cov and xccov normalize into.
public struct FileCoverage: Equatable, Sendable {
    public var file: String
    public var lines: [LineCoverage]

    public init(file: String, lines: [LineCoverage]) {
        self.file = file
        self.lines = lines
    }
}

/// Per-function coverage as reported directly by xccov: a declaration anchor line
/// plus executable/covered line counts. No synthetic line positions — merging uses
/// the anchor, so functions xccov never reported (e.g. `@ViewBuilder` helpers Xcode
/// omits) correctly fall through to "missing" rather than absorbing a neighbor's data.
public struct FunctionCoverage: Equatable, Sendable {
    public var file: String
    public var name: String
    public var anchorLine: Int
    public var executableLines: Int
    public var coveredLines: Int

    public init(file: String, name: String, anchorLine: Int, executableLines: Int, coveredLines: Int) {
        self.file = file
        self.name = name
        self.anchorLine = anchorLine
        self.executableLines = executableLines
        self.coveredLines = coveredLines
    }

    /// xccov reports each closure as its own entry (`"closure #1 in …"`). Those are
    /// nested inside a function's span and must not be mistaken for the function itself.
    public var isClosure: Bool {
        name.contains("closure ")
    }
}

/// Coverage in whichever shape its source natively produces. llvm-cov yields true
/// per-line data; xccov yields per-function counts. Merging dispatches on the case,
/// so neither source is forced into the other's granularity.
public enum Coverage: Sendable {
    case lines([FileCoverage])
    case functions([FunctionCoverage])
}

/// A function joined to its measured coverage. `coverage == nil` means no coverage
/// data overlapped the function's span (the "missing" case).
public struct MergedFunction: Equatable, Sendable {
    public var function: FunctionCC
    public var coverage: Double?

    public init(function: FunctionCC, coverage: Double?) {
        self.function = function
        self.coverage = coverage
    }
}

/// A scored function ready for reporting. `coverage` retains the *measured* value
/// (nil if missing) for display; `crap` is computed after applying the missing policy.
public struct CrapEntry: Equatable, Sendable {
    public var function: FunctionCC
    public var coverage: Double?
    public var crap: Double?

    public init(function: FunctionCC, coverage: Double?, crap: Double?) {
        self.function = function
        self.coverage = coverage
        self.crap = crap
    }
}

/// How to score a function that has complexity but no coverage data.
public enum MissingPolicy: String, Sendable, CaseIterable {
    case pessimistic   // treat as 0% covered — surfaces unmapped code
    case optimistic    // treat as 100% covered — quiet during development
    case skip          // drop from results entirely
}
