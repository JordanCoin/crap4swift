import Foundation

/// SARIF 2.1.0 output — the standard findings format GitHub Code Scanning, VS Code,
/// and other tools ingest. Each function over threshold becomes a `warning` result
/// anchored to its source region, so crap4swift's flags show up as inline
/// annotations on a PR's changed lines.
public enum Sarif {
    static let ruleId = "crap-over-threshold"

    public static func build(entries: [CrapEntry], threshold: Double) -> SarifLog {
        let results = entries
            .filter { ($0.crap ?? 0) > threshold }
            .map { entry -> SarifLog.Result in
                let cov = entry.coverage.map { "\(Int($0 * 100))%" } ?? "n/a"
                let text = "\(entry.function.name) — CRAP \(fmt(entry.crap ?? 0)) "
                    + "(complexity \(entry.function.complexity), coverage \(cov)) "
                    + "exceeds threshold \(fmt(threshold))"
                return SarifLog.Result(
                    ruleId: ruleId,
                    level: "warning",
                    message: .init(text: text),
                    locations: [.init(physicalLocation: .init(
                        artifactLocation: .init(uri: relativeURI(entry.function.file)),
                        region: .init(startLine: entry.function.startLine, endLine: entry.function.endLine)
                    ))],
                    properties: .init(crap: entry.crap, complexity: entry.function.complexity, coverage: entry.coverage)
                )
            }
        return SarifLog(results: results)
    }

    public static func jsonString(entries: [CrapEntry], threshold: Double) -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return (try? String(decoding: encoder.encode(build(entries: entries, threshold: threshold)), as: UTF8.self)) ?? "{}"
    }

    private static func fmt(_ d: Double) -> String {
        d == d.rounded() ? String(Int(d)) : String(format: "%.1f", d)
    }

    /// SARIF URIs should be repo-relative; strip a leading absolute prefix if present.
    private static func relativeURI(_ path: String) -> String {
        if let range = path.range(of: "/Sources/") { return "Sources/" + path[range.upperBound...] }
        return path
    }
}

/// Minimal SARIF 2.1.0 shape (only what crap4swift emits).
public struct SarifLog: Encodable {
    public let version = "2.1.0"
    public let schema = "https://json.schemastore.org/sarif-2.1.0.json"
    public let runs: [Run]

    public init(results: [Result]) {
        self.runs = [Run(
            tool: .init(driver: .init(
                name: "crap4swift",
                informationUri: "https://github.com/JordanCoin/crap4swift",
                rules: [.init(
                    id: Sarif.ruleId,
                    name: "CrapOverThreshold",
                    shortDescription: .init(text: "Function's CRAP score exceeds the threshold (complex and under-tested)")
                )]
            )),
            results: results
        )]
    }

    enum CodingKeys: String, CodingKey {
        case version, runs
        case schema = "$schema"
    }

    public struct Run: Encodable {
        public let tool: Tool
        public let results: [Result]
    }
    public struct Tool: Encodable { public let driver: Driver }
    public struct Driver: Encodable {
        public let name: String
        public let informationUri: String
        public let rules: [Rule]
    }
    public struct Rule: Encodable {
        public let id: String
        public let name: String
        public let shortDescription: Text
    }
    public struct Result: Encodable {
        public let ruleId: String
        public let level: String
        public let message: Text
        public let locations: [Location]
        public let properties: Properties
    }
    public struct Text: Encodable { public let text: String }
    public struct Location: Encodable { public let physicalLocation: PhysicalLocation }
    public struct PhysicalLocation: Encodable {
        public let artifactLocation: ArtifactLocation
        public let region: Region
    }
    public struct ArtifactLocation: Encodable { public let uri: String }
    public struct Region: Encodable { public let startLine: Int; public let endLine: Int }
    public struct Properties: Encodable {
        public let crap: Double?
        public let complexity: Int
        public let coverage: Double?
    }
}
