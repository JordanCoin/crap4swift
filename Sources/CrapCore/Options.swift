import Foundation

/// Output format. Lives in CrapCore so `Options` (and its tests) can reference it.
public enum ReportFormat: String {
    case human
    case json
    case review // agent-review JSON (CRAP + lint per changed function)
    case sarif   // SARIF 2.1.0 for GitHub Code Scanning
    case html    // self-contained dashboard
    case shields // shields.io endpoint badge JSON
}

/// Everything the CLI parses from argv, as plain data. Kept out of the executable
/// shell so argument parsing is a pure, unit-tested function instead of a 38-branch
/// `main()`.
public struct Options: Equatable {
    public var paths: [String] = []
    public var excludes: [String] = [".build", "/Tests/"]
    public var threshold: Double = 30
    public var missing: MissingPolicy = .skip
    public var format: ReportFormat = .human
    public var llvmJSON: String?
    public var xccovJSON: String?
    public var xcresult: String?
    public var spmDir: String?
    public var xcodeproj: String?
    public var xcworkspace: String?
    public var scheme: String?
    public var destination: String = Xcodebuild.defaultDestination
    public var onlyTesting: [String] = []
    public var changedBase: String?
    public var baselineFile: String?
    public var failRegression = false
    public var showHelp = false

    public init() {}

    public enum OptionsError: Error, Equatable, CustomStringConvertible {
        case missingValue(String)
        case invalidNumber(String)
        case invalidMissing
        case invalidFormat
        case unknown(String)
        case coverageSourceCount
        case schemeRequired

        public var description: String {
            switch self {
            case .missingValue(let f): return "\(f) requires a value"
            case .invalidNumber(let f): return "\(f) must be a number"
            case .invalidMissing: return "--missing must be pessimistic|optimistic|skip"
            case .invalidFormat: return "--format must be human|json|review|sarif|html|shields"
            case .unknown(let a): return "unknown argument: \(a)"
            case .coverageSourceCount:
                return "provide exactly one of --spm / --xcodeproj / --xcworkspace / --llvm-json / --xccov-json / --xcresult"
            case .schemeRequired: return "--xcodeproj/--xcworkspace requires --scheme"
            }
        }
    }

    /// Parse argv (without the program name). Throws `OptionsError` on any problem,
    /// so the executable can print it and exit — parsing itself stays pure.
    public static func parse(_ args: [String]) throws -> Options {
        var options = Options()
        var index = 0
        func value(_ flag: String) throws -> String {
            index += 1
            guard index < args.count else { throw OptionsError.missingValue(flag) }
            return args[index]
        }

        while index < args.count {
            let arg = args[index]
            switch arg {
            case "-h", "--help": options.showHelp = true; return options
            case "--path": options.paths.append(try value(arg))
            case "--exclude": options.excludes.append(try value(arg))
            case "--threshold":
                let raw = try value(arg)
                guard let t = Double(raw) else { throw OptionsError.invalidNumber(arg) }
                options.threshold = t
            case "--strict": options.threshold = 8
            case "--missing":
                guard let p = MissingPolicy(rawValue: try value(arg)) else { throw OptionsError.invalidMissing }
                options.missing = p
            case "--format":
                guard let f = ReportFormat(rawValue: try value(arg)) else { throw OptionsError.invalidFormat }
                options.format = f
            case "--llvm-json": options.llvmJSON = try value(arg)
            case "--xccov-json": options.xccovJSON = try value(arg)
            case "--xcresult": options.xcresult = try value(arg)
            case "--spm": options.spmDir = try value(arg)
            case "--xcodeproj": options.xcodeproj = try value(arg)
            case "--xcworkspace": options.xcworkspace = try value(arg)
            case "--scheme": options.scheme = try value(arg)
            case "--destination": options.destination = try value(arg)
            case "--only-testing": options.onlyTesting.append(try value(arg))
            case "--changed": options.changedBase = try value(arg)
            case "--baseline": options.baselineFile = try value(arg)
            case "--fail-regression": options.failRegression = true
            default: throw OptionsError.unknown(arg)
            }
            index += 1
        }

        // `--spm` defaults the source root to the package's Sources/.
        if options.paths.isEmpty {
            options.paths = [options.spmDir.map { $0 + "/Sources" } ?? "Sources"]
        }
        try options.validate()
        return options
    }

    /// The coverage-source flags (order matters only for error reporting).
    public var coverageSources: [String?] {
        [spmDir, xcodeproj, xcworkspace, llvmJSON, xccovJSON, xcresult]
    }

    func validate() throws {
        guard coverageSources.compactMap({ $0 }).count == 1 else { throw OptionsError.coverageSourceCount }
        if (xcodeproj != nil || xcworkspace != nil) && scheme == nil { throw OptionsError.schemeRequired }
    }
}
