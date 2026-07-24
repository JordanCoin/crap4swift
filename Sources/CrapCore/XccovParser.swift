import Foundation

/// Parses `xcrun xccov view --report --json <Result.xcresult>` into per-function
/// coverage.
///
/// xccov reports coverage *per function*: `{lineNumber, executableLines,
/// coveredLines}`, with no per-line positions. We keep it in that native shape
/// (`FunctionCoverage`) and match on the declaration anchor at merge time. This
/// avoids fabricating line positions — critical because a function xccov never
/// reports (e.g. a `@ViewBuilder` helper Xcode omits from coverage) must read as
/// "missing", not inherit a neighbor's numbers.
public enum XccovParser {
    public static func parse(_ data: Data) throws -> [FunctionCoverage] {
        let report: Report
        do {
            report = try JSONDecoder().decode(Report.self, from: data)
        } catch {
            throw CoverageError.decodingFailed("\(error)")
        }

        var result: [FunctionCoverage] = []
        for target in report.targets {
            for file in target.files {
                for function in file.functions {
                    result.append(
                        FunctionCoverage(
                            file: file.path,
                            name: function.name,
                            anchorLine: function.lineNumber,
                            executableLines: function.executableLines,
                            coveredLines: function.coveredLines
                        )
                    )
                }
            }
        }
        return result
    }

    /// Parse directly into the unified `Coverage` shape.
    public static func parseCoverage(_ data: Data) throws -> Coverage {
        .functions(try parse(data))
    }
}

// MARK: - xccov JSON shapes

extension XccovParser {
    struct Report: Decodable {
        let targets: [Target]
    }

    struct Target: Decodable {
        let files: [File]
    }

    struct File: Decodable {
        let path: String
        let functions: [Function]
    }

    struct Function: Decodable {
        let name: String
        let lineNumber: Int
        let executableLines: Int
        let coveredLines: Int
    }
}
