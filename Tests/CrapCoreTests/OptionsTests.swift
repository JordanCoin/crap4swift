import Testing
import Foundation
@testable import CrapCore

@Suite("CLI options parsing")
struct OptionsTests {
    @Test("parses a typical SPM invocation with defaults")
    func spmDefaults() throws {
        let o = try Options.parse(["--spm", "/pkg"])
        #expect(o.spmDir == "/pkg")
        #expect(o.paths == ["/pkg/Sources"])   // default derived from --spm
        #expect(o.threshold == 30)
        #expect(o.missing == .skip)
        #expect(o.format == .human)
    }

    @Test("--strict sets threshold 8; --threshold parses a number")
    func thresholds() throws {
        #expect(try Options.parse(["--spm", ".", "--strict"]).threshold == 8)
        #expect(try Options.parse(["--spm", ".", "--threshold", "45"]).threshold == 45)
    }

    @Test("repeatable flags accumulate")
    func repeatable() throws {
        let o = try Options.parse(["--spm", ".", "--path", "A", "--path", "B", "--only-testing", "T1", "--only-testing", "T2"])
        #expect(o.paths == ["A", "B"])
        #expect(o.onlyTesting == ["T1", "T2"])
    }

    @Test("parses every format")
    func formats() throws {
        for f in ["human", "json", "review", "sarif", "html"] {
            #expect(try Options.parse(["--spm", ".", "--format", f]).format == ReportFormat(rawValue: f))
        }
    }

    @Test("--help short-circuits before validation")
    func help() throws {
        let o = try Options.parse(["--help"])   // no coverage source, but help wins
        #expect(o.showHelp == true)
    }

    @Test("requires exactly one coverage source")
    func coverageSourceCount() {
        #expect(throws: Options.OptionsError.coverageSourceCount) { try Options.parse([]) }
        #expect(throws: Options.OptionsError.coverageSourceCount) { try Options.parse(["--spm", ".", "--xcresult", "r"]) }
    }

    @Test("--xcodeproj requires --scheme")
    func schemeRequired() {
        #expect(throws: Options.OptionsError.schemeRequired) { try Options.parse(["--xcodeproj", "A.xcodeproj"]) }
        #expect(throws: Never.self) { _ = try Options.parse(["--xcodeproj", "A.xcodeproj", "--scheme", "A"]) }
    }

    @Test("bad values and unknown flags throw typed errors")
    func errors() {
        #expect(throws: Options.OptionsError.invalidNumber("--threshold")) { try Options.parse(["--spm", ".", "--threshold", "abc"]) }
        #expect(throws: Options.OptionsError.invalidMissing) { try Options.parse(["--spm", ".", "--missing", "nope"]) }
        #expect(throws: Options.OptionsError.invalidFormat) { try Options.parse(["--spm", ".", "--format", "xml"]) }
        #expect(throws: Options.OptionsError.unknown("--wat")) { try Options.parse(["--spm", ".", "--wat"]) }
        #expect(throws: Options.OptionsError.missingValue("--threshold")) { try Options.parse(["--spm", ".", "--threshold"]) }
    }
}

@Suite("Source file discovery")
struct SourceFilesTests {
    private func makeTree() throws -> String {
        let base = FileManager.default.temporaryDirectory.appendingPathComponent("crap4swift-src-\(UUID().uuidString)")
        let fm = FileManager.default
        try fm.createDirectory(at: base.appendingPathComponent("Sources"), withIntermediateDirectories: true)
        try fm.createDirectory(at: base.appendingPathComponent("Tests"), withIntermediateDirectories: true)
        try fm.createDirectory(at: base.appendingPathComponent(".build"), withIntermediateDirectories: true)
        try Data("//".utf8).write(to: base.appendingPathComponent("Sources/A.swift"))
        try Data("//".utf8).write(to: base.appendingPathComponent("Sources/B.swift"))
        try Data("//".utf8).write(to: base.appendingPathComponent("Sources/notes.md"))
        try Data("//".utf8).write(to: base.appendingPathComponent("Tests/ATests.swift"))
        try Data("//".utf8).write(to: base.appendingPathComponent(".build/Generated.swift"))
        return base.path
    }

    @Test("finds .swift files and honors excludes")
    func discovers() throws {
        let root = try makeTree()
        let files = SourceFiles.discover(paths: [root], excludes: [".build", "/Tests/"])
        let names = Set(files.map { $0.lastPathComponent })
        #expect(names == ["A.swift", "B.swift"])   // md skipped; Tests + .build excluded
    }

    @Test("a direct .swift file path is returned as-is")
    func directFile() throws {
        let root = try makeTree()
        let files = SourceFiles.discover(paths: [root + "/Sources/A.swift"], excludes: [])
        #expect(files.map(\.lastPathComponent) == ["A.swift"])
    }
}
