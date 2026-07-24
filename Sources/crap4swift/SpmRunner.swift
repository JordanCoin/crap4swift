import Foundation
import CrapCore

/// Door 2: run a Swift package's tests with coverage, then read the coverage SwiftPM
/// produces. Cross-platform — `swift test --enable-code-coverage` and the emitted
/// `llvm-cov` JSON are identical on macOS and Linux.
enum SpmRunner {
    enum SpmError: Error, CustomStringConvertible {
        case buildOrTestUnavailable(String)
        case parse(String)

        var description: String {
            switch self {
            case .buildOrTestUnavailable(let s): return s
            case .parse(let s): return s
            }
        }
    }

    static func generateCoverage(packageDir: String) throws -> Coverage {
        // 1. Run the tests with coverage. Stream so the engineer sees progress.
        //    Ignore the exit status: individual test failures still produce valid
        //    coverage, and CRAP is about coverage, not pass/fail.
        FileHandle.standardError.write(Data("crap4swift: running `swift test --enable-code-coverage` in \(packageDir)…\n".utf8))
        Subprocess.stream("swift", ["test", "--enable-code-coverage"], in: packageDir, stdoutToStderr: true)

        // 2. Locate the coverage JSON SwiftPM wrote — on disk, not via a second
        //    `swift` call (capturing SwiftPM's stdout deadlocks on Linux).
        guard let path = SpmCoverage.findCodecovJSON(inBuildDir: packageDir + "/.build") else {
            throw SpmError.buildOrTestUnavailable(
                "could not locate coverage JSON under \(packageDir)/.build — `swift test` likely failed to build"
            )
        }

        // 3. Parse the llvm-cov export SwiftPM generated.
        do {
            return try LlvmCovParser.parseCoverage(Data(contentsOf: URL(fileURLWithPath: path)))
        } catch {
            throw SpmError.parse("failed to parse coverage JSON at \(path): \(error)")
        }
    }
}
