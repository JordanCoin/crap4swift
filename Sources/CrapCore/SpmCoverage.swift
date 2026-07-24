import Foundation

/// Pure helpers for the `--spm` auto-run mode. The subprocess execution lives in
/// the executable; locating the coverage file is here so it can be unit-tested
/// without spawning `swift`.
public enum SpmCoverage {
    /// Find the coverage JSON SwiftPM writes under a package's `.build` directory:
    /// `.build/<triple>/debug/codecov/<Package>.json`. We scan for it rather than
    /// asking `swift test --show-codecov-path`, because capturing that subprocess's
    /// stdout deadlocks on Linux (SwiftPM's build child keeps the pipe open).
    public static func findCodecovJSON(inBuildDir buildDir: String) -> String? {
        let fm = FileManager.default
        let root = URL(fileURLWithPath: buildDir)
        guard let triples = try? fm.contentsOfDirectory(
            at: root, includingPropertiesForKeys: [.isDirectoryKey]
        ) else { return nil }

        for triple in triples {
            let codecov = triple.appendingPathComponent("debug/codecov")
            guard let files = try? fm.contentsOfDirectory(
                at: codecov, includingPropertiesForKeys: nil
            ) else { continue }
            if let json = files.first(where: { $0.pathExtension == "json" }) {
                return json.path
            }
        }
        return nil
    }
}
