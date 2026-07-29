import Foundation
import CrapCore

/// Door 2 for iOS apps (macOS only): run `xcodebuild test` on a scheme + simulator,
/// then read coverage from the resulting `.xcresult` via xccov.
enum XcodebuildRunner {
    enum XcodeError: Error, CustomStringConvertible {
        case failed(String)
        var description: String { switch self { case .failed(let s): return s } }
    }

    static func generateCoverage(
        project: String,
        isWorkspace: Bool,
        scheme: String,
        destination: String,
        onlyTesting: [String]
    ) throws -> Coverage {
        let resultPath = FileManager.default.temporaryDirectory
            .appendingPathComponent("crap4swift-\(UUID().uuidString).xcresult").path

        FileHandle.standardError.write(Data("crap4swift: running `xcodebuild test` (\(scheme)) — this builds the app…\n".utf8))
        let args = Xcodebuild.testArgs(
            project: project, isWorkspace: isWorkspace, scheme: scheme,
            destination: destination, resultPath: resultPath, onlyTesting: onlyTesting
        )
        // Ignore exit status: test failures still yield coverage. A build failure
        // shows up as a missing .xcresult below.
        Subprocess.stream("xcodebuild", args, stdoutToStderr: true)

        guard FileManager.default.fileExists(atPath: resultPath) else {
            throw XcodeError.failed("no .xcresult produced — `xcodebuild test` likely failed to build \(scheme)")
        }

        let xccov = Subprocess.capture("xcrun", ["xccov", "view", "--report", "--json", resultPath])
        guard xccov.exit == 0 else {
            throw XcodeError.failed("xccov failed on \(resultPath)")
        }
        return try XccovParser.parseCoverage(Data(xccov.out.utf8))
    }
}
