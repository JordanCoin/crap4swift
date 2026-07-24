import Foundation
import SwiftSyntax
import SwiftParser
import CrapCore

/// Computes cyclomatic complexity per function from Swift source using SwiftSyntax —
/// the compiler's own parser, so result builders, macros, and SwiftUI DSL parse
/// exactly as the compiler sees them.
///
/// Counting rule (matches SwiftLint's `cyclomatic_complexity`): each function starts
/// at 1, and each of the following adds 1 — `if`, `guard`, `for`, `while`, `repeat`,
/// a non-`default` switch `case`, `catch`, `&&`, `||`. Nested named functions are
/// reported as their own entries and excluded from the enclosing function's count;
/// closures count toward the function that contains them.
public enum ComplexityProvider {
    public static func analyze(source: String, file: String) -> [FunctionCC] {
        let tree = Parser.parse(source: source)
        let converter = SourceLocationConverter(fileName: file, tree: tree)
        let collector = FunctionCollector(file: file, converter: converter)
        collector.walk(tree)
        return collector.functions
    }

    public static func analyze(fileURL: URL) throws -> [FunctionCC] {
        let source = try String(contentsOf: fileURL, encoding: .utf8)
        return analyze(source: source, file: fileURL.path)
    }
}

/// Emits one `FunctionCC` per function-like declaration.
final class FunctionCollector: SyntaxVisitor {
    private let file: String
    private let converter: SourceLocationConverter
    private(set) var functions: [FunctionCC] = []

    init(file: String, converter: SourceLocationConverter) {
        self.file = file
        self.converter = converter
        super.init(viewMode: .sourceAccurate)
    }

    override func visit(_ node: FunctionDeclSyntax) -> SyntaxVisitorContinueKind {
        record(name: "\(node.name.text)(…)", decl: Syntax(node), body: node.body)
        return .visitChildren // nested functions get their own entries
    }

    override func visit(_ node: InitializerDeclSyntax) -> SyntaxVisitorContinueKind {
        record(name: "init(…)", decl: Syntax(node), body: node.body)
        return .visitChildren
    }

    private func record(name: String, decl: Syntax, body: CodeBlockSyntax?) {
        guard let body else { return } // protocol requirements / no body → nothing to measure
        let start = decl.startLocation(converter: converter).line
        let end = decl.endLocation(converter: converter).line
        let complexity = 1 + DecisionCounter.count(in: body)
        functions.append(
            FunctionCC(file: file, name: name, startLine: start, endLine: end, complexity: complexity)
        )
    }
}

/// Counts decision points within a function body, without crossing into nested
/// named functions/initializers (those are measured as separate units).
final class DecisionCounter: SyntaxVisitor {
    private(set) var count = 0

    static func count(in body: CodeBlockSyntax) -> Int {
        let counter = DecisionCounter(viewMode: .sourceAccurate)
        counter.walk(body)
        return counter.count
    }

    // Do not descend into nested units — they are their own FunctionCC entries.
    override func visit(_ node: FunctionDeclSyntax) -> SyntaxVisitorContinueKind { .skipChildren }
    override func visit(_ node: InitializerDeclSyntax) -> SyntaxVisitorContinueKind { .skipChildren }

    override func visit(_ node: IfExprSyntax) -> SyntaxVisitorContinueKind { bump() }
    override func visit(_ node: GuardStmtSyntax) -> SyntaxVisitorContinueKind { bump() }
    override func visit(_ node: ForStmtSyntax) -> SyntaxVisitorContinueKind { bump() }
    override func visit(_ node: WhileStmtSyntax) -> SyntaxVisitorContinueKind { bump() }
    override func visit(_ node: RepeatStmtSyntax) -> SyntaxVisitorContinueKind { bump() }
    override func visit(_ node: CatchClauseSyntax) -> SyntaxVisitorContinueKind { bump() }

    override func visit(_ node: SwitchCaseSyntax) -> SyntaxVisitorContinueKind {
        if case .case = node.label { count += 1 } // `default` does not add a path
        return .visitChildren
    }

    override func visit(_ node: BinaryOperatorExprSyntax) -> SyntaxVisitorContinueKind {
        let op = node.operator.text
        if op == "&&" || op == "||" { count += 1 }
        return .visitChildren
    }

    private func bump() -> SyntaxVisitorContinueKind {
        count += 1
        return .visitChildren
    }
}
