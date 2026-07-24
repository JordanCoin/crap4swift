import Testing
import Foundation
@testable import CrapCore

@Suite("SPM auto-run: locating the coverage JSON")
struct SpmCoverageTests {
    /// Build a fake `.build/<triple>/debug/codecov/<name>.json` tree in a temp dir.
    private func makeBuildDir(triple: String, jsonName: String?) throws -> String {
        let base = FileManager.default.temporaryDirectory
            .appendingPathComponent("crap4swift-test-\(triple)-\(jsonName ?? "none")-\(UUID().uuidString)")
        let codecov = base.appendingPathComponent(".build/\(triple)/debug/codecov")
        try FileManager.default.createDirectory(at: codecov, withIntermediateDirectories: true)
        if let jsonName {
            try Data("{}".utf8).write(to: codecov.appendingPathComponent(jsonName))
        }
        return base.appendingPathComponent(".build").path
    }

    @Test("finds the codecov JSON under the triple dir (linux triple)")
    func findsLinux() throws {
        let buildDir = try makeBuildDir(triple: "x86_64-unknown-linux-gnu", jsonName: "Pkg.json")
        let found = SpmCoverage.findCodecovJSON(inBuildDir: buildDir)
        #expect(found?.hasSuffix("/x86_64-unknown-linux-gnu/debug/codecov/Pkg.json") == true)
    }

    @Test("finds the codecov JSON under the triple dir (macos triple)")
    func findsMac() throws {
        let buildDir = try makeBuildDir(triple: "arm64-apple-macosx", jsonName: "Pkg.json")
        let found = SpmCoverage.findCodecovJSON(inBuildDir: buildDir)
        #expect(found?.hasSuffix("/arm64-apple-macosx/debug/codecov/Pkg.json") == true)
    }

    @Test("returns nil when no coverage JSON was produced")
    func noJSON() throws {
        let buildDir = try makeBuildDir(triple: "arm64-apple-macosx", jsonName: nil)
        #expect(SpmCoverage.findCodecovJSON(inBuildDir: buildDir) == nil)
    }

    @Test("returns nil when the build dir doesn't exist")
    func noBuildDir() {
        #expect(SpmCoverage.findCodecovJSON(inBuildDir: "/nonexistent/.build") == nil)
    }
}
