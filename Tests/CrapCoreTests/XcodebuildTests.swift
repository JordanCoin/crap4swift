import Testing
@testable import CrapCore

@Suite("xcodebuild arg construction")
struct XcodebuildTests {
    @Test("builds a project test invocation with coverage + result bundle")
    func projectArgs() {
        let args = Xcodebuild.testArgs(
            project: "App.xcodeproj", isWorkspace: false, scheme: "App",
            destination: "platform=iOS Simulator,name=iPhone 16", resultPath: "/tmp/r.xcresult"
        )
        #expect(args.first == "test")
        #expect(args.contains("-project"))
        #expect(!args.contains("-workspace"))
        #expect(contiguous(args, ["-scheme", "App"]))
        #expect(contiguous(args, ["-resultBundlePath", "/tmp/r.xcresult"]))
        #expect(contiguous(args, ["-enableCodeCoverage", "YES"]))
    }

    @Test("appends -only-testing for each scoped target")
    func onlyTesting() {
        let args = Xcodebuild.testArgs(
            project: "App.xcodeproj", isWorkspace: false, scheme: "App",
            destination: Xcodebuild.defaultDestination, resultPath: "/tmp/r.xcresult",
            onlyTesting: ["AppTests", "CoreTests"]
        )
        #expect(args.contains("-only-testing:AppTests"))
        #expect(args.contains("-only-testing:CoreTests"))
    }

    @Test("uses -workspace when isWorkspace is true")
    func workspaceArgs() {
        let args = Xcodebuild.testArgs(
            project: "App.xcworkspace", isWorkspace: true, scheme: "App",
            destination: Xcodebuild.defaultDestination, resultPath: "/tmp/r.xcresult"
        )
        #expect(args.contains("-workspace"))
        #expect(!args.contains("-project"))
    }

    private func contiguous(_ haystack: [String], _ needle: [String]) -> Bool {
        guard let i = haystack.firstIndex(of: needle[0]) else { return false }
        return Array(haystack[i..<min(i + needle.count, haystack.count)]) == needle
    }
}
