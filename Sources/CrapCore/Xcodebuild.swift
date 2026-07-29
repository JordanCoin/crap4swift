import Foundation

/// Pure argument construction for the iOS Door-2 path. The subprocess execution
/// lives in the executable; the arg list is here so it can be unit-tested.
public enum Xcodebuild {
    public static let defaultDestination = "platform=iOS Simulator,name=iPhone 16"

    public static func testArgs(
        project: String,
        isWorkspace: Bool,
        scheme: String,
        destination: String,
        resultPath: String,
        onlyTesting: [String] = []
    ) -> [String] {
        var args = [
            "test",
            isWorkspace ? "-workspace" : "-project", project,
            "-scheme", scheme,
            "-destination", destination,
            "-resultBundlePath", resultPath,
            "-enableCodeCoverage", "YES",
        ]
        // Scope which test targets run (e.g. skip slow UI tests).
        for target in onlyTesting { args += ["-only-testing:\(target)"] }
        return args
    }
}
