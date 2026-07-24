import Foundation
import CrapCore

/// Runs SwiftLint on a set of files and parses its violations. Optional by design:
/// if `swiftlint` isn't installed (e.g. a lean Linux CI), it degrades to no lint
/// data rather than failing the run.
enum SwiftLintRunner {
    static func violations(forFiles files: [String]) -> [LintViolation] {
        guard !files.isEmpty else { return [] }

        let probe = Subprocess.capture("which", ["swiftlint"])
        guard probe.exit == 0, !probe.out.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            FileHandle.standardError.write(Data("crap4swift: swiftlint not found — skipping lint\n".utf8))
            return []
        }

        // SwiftLint exits non-zero when violations exist — that's expected, so parse
        // stdout regardless of exit code.
        let result = Subprocess.capture("swiftlint", ["lint", "--quiet", "--reporter", "json"] + files)
        guard !result.out.isEmpty else { return [] }
        return (try? SwiftLintParser.parse(Data(result.out.utf8))) ?? []
    }
}
