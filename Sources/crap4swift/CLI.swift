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
        var paths: [String] = []
        var excludes: [String] = [".build", "/Tests/"]
        var threshold = 30.0
        var missing: MissingPolicy = .skip
        var format: ReportFormat = .human
        var llvmJSON: String?
        var xccovJSON: String?
        var xcresult: String?
        var spmDir: String?
        var xcodeproj: String?
        var xcworkspace: String?
        var scheme: String?
        var destination = Xcodebuild.defaultDestination
        var onlyTesting: [String] = []
        var changedBase: String?
        var baselineFile: String?
        var failRegression = false

        let args = Array(CommandLine.arguments.dropFirst())
        var i = 0
        func value(_ flag: String) -> String {
            i += 1
            guard i < args.count else { fail("\(flag) requires a value") }
            return args[i]
        }
        while i < args.count {
            let arg = args[i]
            switch arg {
            case "-h", "--help": print(usage); exit(ExitCode.clean.rawValue)
            case "--path": paths.append(value(arg))
            case "--exclude": excludes.append(value(arg))
            case "--threshold":
                guard let t = Double(value(arg)) else { fail("--threshold must be a number") }
                threshold = t
            case "--strict": threshold = 8.0
            case "--missing":
                guard let policy = MissingPolicy(rawValue: value(arg)) else {
                    fail("--missing must be pessimistic|optimistic|skip")
                }
                missing = policy
            case "--format":
                guard let f = ReportFormat(rawValue: value(arg)) else { fail("--format must be human|json|review|sarif|html") }
                format = f
            case "--llvm-json": llvmJSON = value(arg)
            case "--xccov-json": xccovJSON = value(arg)
            case "--xcresult": xcresult = value(arg)
            case "--spm": spmDir = value(arg)
            case "--xcodeproj": xcodeproj = value(arg)
            case "--xcworkspace": xcworkspace = value(arg)
            case "--scheme": scheme = value(arg)
            case "--destination": destination = value(arg)
            case "--only-testing": onlyTesting.append(value(arg))
            case "--changed": changedBase = value(arg)
            case "--baseline": baselineFile = value(arg)
            case "--fail-regression": failRegression = true
            default: fail("unknown argument: \(arg)")
            }
            i += 1
        }
        // Door 2 (`--spm`) defaults the source root to the package's Sources/.
        if paths.isEmpty {
            paths = [spmDir.map { $0 + "/Sources" } ?? "Sources"]
        }

        let coverage = loadCoverage(
            spmDir: spmDir, llvmJSON: llvmJSON, xccovJSON: xccovJSON, xcresult: xcresult,
            xcodeproj: xcodeproj, xcworkspace: xcworkspace, scheme: scheme, destination: destination,
            onlyTesting: onlyTesting
        )
        let sourceFiles = paths
            .flatMap { swiftFiles(under: $0, excludes: excludes) }
        if sourceFiles.isEmpty { fail("no .swift files found under: \(paths.joined(separator: ", "))") }

        var entries: [CrapEntry]
        do {
            entries = try Pipeline.run(sourceFiles: sourceFiles, coverage: coverage, missing: missing)
        } catch {
            fail("analysis failed: \(error)")
        }

        // PR scope: keep only functions touched vs the base branch.
        if let base = changedBase {
            let gitDir = spmDir ?? "."
            let diff = Subprocess.capture("git", ["-C", gitDir, "diff", "--unified=0", "\(base)...HEAD"])
            if diff.exit != 0 {
                fail("`git diff \(base)...HEAD` failed in \(gitDir) — is it a git repo with that base?")
            }
            let ranges = DiffScope.changedRanges(fromUnifiedDiff: diff.out)
            entries = DiffScope.filter(entries, toChanged: ranges)
        }

        // Baseline regression check (optional).
        var regressed = false
        if let baselineFile {
            do {
                let baseline = try Baseline.parse(Data(contentsOf: URL(fileURLWithPath: baselineFile)))
                let delta = DeltaReport.build(current: entries, baseline: baseline)
                regressed = delta.hasRegression
                if delta.hasRegression {
                    FileHandle.standardError.write(Data("crap4swift: \(delta.regressions.count) regression(s) vs baseline:\n".utf8))
                    for r in delta.regressions.sorted(by: { ($0.delta ?? 0) > ($1.delta ?? 0) }) {
                        let line = "  \(r.function.name)  \(fmt(r.baselineCrap ?? 0)) → \(fmt(r.crap))  (+\(fmt(r.delta ?? 0)))\n"
                        FileHandle.standardError.write(Data(line.utf8))
                    }
                }
            } catch {
                fail("failed to load baseline: \(error)")
            }
        }

        // Output.
        switch format {
        case .review, .html:
            let files = Array(Set(entries.map { $0.function.file }))
            let violations = SwiftLintRunner.violations(forFiles: files)
            let report = ReviewReport.build(entries: entries, violations: violations, threshold: threshold, base: changedBase)
            print(format == .html ? HtmlReport.render(report) : report.jsonString())
        case .sarif:
            print(Sarif.jsonString(entries: entries, threshold: threshold))
        case .human, .json:
            print(Reporter.render(entries, threshold: threshold, format: format))
        }

        let overThreshold = exceedsThreshold(entries, threshold: threshold)
        let gateFailed = overThreshold || (failRegression && regressed)
        exit(gateFailed ? ExitCode.exceeded.rawValue : ExitCode.clean.rawValue)
    }

    static func fmt(_ d: Double) -> String { d == d.rounded() ? String(Int(d)) : String(format: "%.1f", d) }

    // MARK: - Coverage

    static func loadCoverage(
        spmDir: String?, llvmJSON: String?, xccovJSON: String?, xcresult: String?,
        xcodeproj: String?, xcworkspace: String?, scheme: String?, destination: String,
        onlyTesting: [String]
    ) -> Coverage {
        let provided = [spmDir, llvmJSON, xccovJSON, xcresult, xcodeproj, xcworkspace].compactMap { $0 }
        guard provided.count == 1 else {
            fail("provide exactly one of --spm / --xcodeproj / --xcworkspace / --llvm-json / --xccov-json / --xcresult")
        }
        do {
            if let dir = spmDir {
                return try SpmRunner.generateCoverage(packageDir: dir)
            }
            if let project = xcodeproj ?? xcworkspace {
                guard let scheme else { fail("--xcodeproj/--xcworkspace requires --scheme") }
                return try XcodebuildRunner.generateCoverage(
                    project: project, isWorkspace: xcworkspace != nil, scheme: scheme,
                    destination: destination, onlyTesting: onlyTesting
                )
            }
            if let path = llvmJSON {
                return try LlvmCovParser.parseCoverage(Data(contentsOf: URL(fileURLWithPath: path)))
            }
            if let path = xccovJSON {
                return try XccovParser.parseCoverage(Data(contentsOf: URL(fileURLWithPath: path)))
            }
            return try XccovParser.parseCoverage(runXccov(on: xcresult!))
        } catch {
            fail("failed to load coverage: \(error)")
        }
    }

    static func runXccov(on bundle: String) -> Data {
        let result = Subprocess.capture("xcrun", ["xccov", "view", "--report", "--json", bundle])
        if result.exit != 0 { fail("xccov exited \(result.exit) for \(bundle)") }
        return Data(result.out.utf8)
    }

    // MARK: - Source discovery

    static func swiftFiles(under root: String, excludes: [String]) -> [URL] {
        let fm = FileManager.default
        var isDir: ObjCBool = false
        guard fm.fileExists(atPath: root, isDirectory: &isDir) else { return [] }
        let url = URL(fileURLWithPath: root)
        if !isDir.boolValue {
            return root.hasSuffix(".swift") ? [url] : []
        }
        guard let enumerator = fm.enumerator(at: url, includingPropertiesForKeys: nil) else { return [] }
        var result: [URL] = []
        for case let file as URL in enumerator where file.pathExtension == "swift" {
            if excludes.contains(where: { file.path.contains($0) }) { continue }
            result.append(file)
        }
        return result
    }
}
