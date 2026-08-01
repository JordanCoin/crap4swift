import Foundation
import CrapCore
import CrapSyntax

// Exit codes mirror crap4java: 0 clean · 1 usage error · 2 threshold exceeded.
enum ExitCode: Int32 { case clean = 0, usage = 1, exceeded = 2 }

@main
struct CLI {
    static let usage = """
    crap4swift — Change Risk Anti-Patterns for Swift

    USAGE: crap4swift (--spm <dir> | --xcodeproj <p> --scheme <s> | --llvm-json <f>
                       | --xccov-json <f> | --xcresult <p>) [--path <dir>]... [options]

    COVERAGE (choose one):
      --spm <dir>              a Swift package — crap4swift runs its tests with coverage
      --xcodeproj <path>       an iOS app — runs `xcodebuild test` (needs --scheme)
      --xcworkspace <path>     an .xcworkspace — runs `xcodebuild test` (needs --scheme)
        --scheme <name>        scheme to test
        --destination <dest>   xcodebuild destination (default: iPhone 16 simulator)
        --only-testing <t>     restrict to a test target (repeatable; skips UI tests)
      --llvm-json <file>       llvm-cov export JSON (swift test --enable-code-coverage)
      --xccov-json <file>      xccov report JSON (xcrun xccov view --report --json)
      --xcresult <path>        .xcresult bundle — crap4swift runs xccov for you

    SOURCE:
      --path <dir|file>        source root to analyze (repeatable; default: Sources)
      --exclude <substr>       skip paths containing this substring (repeatable)

    SCORING & GATE:
      --threshold <N>          CRAP threshold (default 30)
      --strict                 shorthand for --threshold 8 (Uncle Bob's stricter bar)
      --missing <policy>       pessimistic | optimistic | skip (default: skip)
      --changed <base>         only report functions touched vs <base> — PR scope
      --baseline <file>        compare against a prior `--format json` report
      --fail-regression        exit 2 if any function's CRAP rose vs --baseline

    OUTPUT:
      --format <fmt>           human | json | review | sarif | html (default: human)
                               review = agent JSON (CRAP + SwiftLint per changed fn)
                               sarif  = GitHub Code Scanning; html = dashboard
      -h, --help
    """

    static func fail(_ message: String) -> Never {
        FileHandle.standardError.write(Data(("error: " + message + "\n").utf8))
        exit(ExitCode.usage.rawValue)
    }

    static func main() {
        let options: Options
        do {
            options = try Options.parse(Array(CommandLine.arguments.dropFirst()))
        } catch {
            fail("\(error)")
        }
        if options.showHelp { print(usage); exit(ExitCode.clean.rawValue) }

        let coverage = loadCoverage(options)
        let sourceFiles = SourceFiles.discover(paths: options.paths, excludes: options.excludes)
        if sourceFiles.isEmpty { fail("no .swift files found under: \(options.paths.joined(separator: ", "))") }

        var entries: [CrapEntry]
        do {
            entries = try Pipeline.run(sourceFiles: sourceFiles, coverage: coverage, missing: options.missing)
        } catch {
            fail("analysis failed: \(error)")
        }

        // PR scope: keep only functions touched vs the base branch.
        if let base = options.changedBase {
            let gitDir = options.spmDir ?? "."
            let diff = Subprocess.capture("git", ["-C", gitDir, "diff", "--unified=0", "\(base)...HEAD"])
            if diff.exit != 0 {
                fail("`git diff \(base)...HEAD` failed in \(gitDir) — is it a git repo with that base?")
            }
            entries = DiffScope.filter(entries, toChanged: DiffScope.changedRanges(fromUnifiedDiff: diff.out))
        }

        let regressed = checkRegression(options, entries: entries)
        emit(options, entries: entries)

        let gateFailed = exceedsThreshold(entries, threshold: options.threshold)
            || (options.failRegression && regressed)
        exit(gateFailed ? ExitCode.exceeded.rawValue : ExitCode.clean.rawValue)
    }

    // MARK: - Baseline

    static func checkRegression(_ options: Options, entries: [CrapEntry]) -> Bool {
        guard let file = options.baselineFile else { return false }
        do {
            let baseline = try Baseline.parse(Data(contentsOf: URL(fileURLWithPath: file)))
            let delta = DeltaReport.build(current: entries, baseline: baseline)
            if delta.hasRegression {
                FileHandle.standardError.write(Data("crap4swift: \(delta.regressions.count) regression(s) vs baseline:\n".utf8))
                for r in delta.regressions.sorted(by: { ($0.delta ?? 0) > ($1.delta ?? 0) }) {
                    let line = "  \(r.function.name)  \(fmt(r.baselineCrap ?? 0)) → \(fmt(r.crap))  (+\(fmt(r.delta ?? 0)))\n"
                    FileHandle.standardError.write(Data(line.utf8))
                }
            }
            return delta.hasRegression
        } catch {
            fail("failed to load baseline: \(error)")
        }
    }

    // MARK: - Output

    static func emit(_ options: Options, entries: [CrapEntry]) {
        switch options.format {
        case .review, .html:
            let files = Array(Set(entries.map { $0.function.file }))
            let violations = SwiftLintRunner.violations(forFiles: files)
            let report = ReviewReport.build(entries: entries, violations: violations, threshold: options.threshold, base: options.changedBase)
            print(options.format == .html ? HtmlReport.render(report) : report.jsonString())
        case .sarif:
            print(Sarif.jsonString(entries: entries, threshold: options.threshold))
        case .shields:
            print(Shields.json(entries: entries, threshold: options.threshold))
        case .human, .json:
            print(Reporter.render(entries, threshold: options.threshold, format: options.format))
        }
    }

    static func fmt(_ d: Double) -> String { d == d.rounded() ? String(Int(d)) : String(format: "%.1f", d) }

    // MARK: - Coverage

    static func loadCoverage(_ o: Options) -> Coverage {
        do {
            if let dir = o.spmDir {
                return try SpmRunner.generateCoverage(packageDir: dir)
            }
            if let project = o.xcodeproj ?? o.xcworkspace {
                return try XcodebuildRunner.generateCoverage(
                    project: project, isWorkspace: o.xcworkspace != nil, scheme: o.scheme!,
                    destination: o.destination, onlyTesting: o.onlyTesting
                )
            }
            if let path = o.llvmJSON {
                return try LlvmCovParser.parseCoverage(Data(contentsOf: URL(fileURLWithPath: path)))
            }
            if let path = o.xccovJSON {
                return try XccovParser.parseCoverage(Data(contentsOf: URL(fileURLWithPath: path)))
            }
            return try XccovParser.parseCoverage(runXccov(on: o.xcresult!))
        } catch {
            fail("failed to load coverage: \(error)")
        }
    }

    static func runXccov(on bundle: String) -> Data {
        let result = Subprocess.capture("xcrun", ["xccov", "view", "--report", "--json", bundle])
        if result.exit != 0 { fail("xccov exited \(result.exit) for \(bundle)") }
        return Data(result.out.utf8)
    }
}
