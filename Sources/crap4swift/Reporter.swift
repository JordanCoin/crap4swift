import Foundation
import CrapCore

enum ReportFormat: String {
    case human
    case json
    case review // agent-review JSON (CRAP + lint per changed function)
    case sarif  // SARIF 2.1.0 for GitHub Code Scanning
    case html   // self-contained dashboard
}

enum Reporter {
    static func render(_ entries: [CrapEntry], threshold: Double, format: ReportFormat) -> String {
        switch format {
        case .json: return json(entries, threshold: threshold)
        default: return human(entries, threshold: threshold)
        }
    }

    private static func human(_ entries: [CrapEntry], threshold: Double) -> String {
        guard !entries.isEmpty else { return "No functions analyzed." }
        var lines: [String] = []
        lines.append(pad("CRAP", 8) + pad("CC", 4) + pad("COV", 6) + "FUNCTION")
        for e in entries {
            let crap = String(format: "%.1f", e.crap ?? 0)
            let cov = e.coverage.map { String(format: "%.0f%%", $0 * 100) } ?? "n/a"
            let flag = (e.crap ?? 0) > threshold ? "  ⚠️" : ""
            let loc = "\(shorten(e.function.file)):\(e.function.startLine)"
            lines.append(pad(crap, 8) + pad("\(e.function.complexity)", 4) + pad(cov, 6) + "\(e.function.name)  \(loc)\(flag)")
        }
        let over = entries.filter { ($0.crap ?? 0) > threshold }.count
        lines.append("")
        lines.append("\(entries.count) functions · \(over) over threshold \(String(format: "%.0f", threshold))")
        return lines.joined(separator: "\n")
    }

    private static func json(_ entries: [CrapEntry], threshold: Double) -> String {
        struct Row: Encodable {
            let file: String, function: String
            let startLine: Int, endLine: Int
            let complexity: Int
            let coverage: Double?
            let crap: Double?
        }
        struct Payload: Encodable {
            let threshold: Double
            let count: Int
            let overThreshold: Int
            let functions: [Row]
        }
        let rows = entries.map {
            Row(file: $0.function.file, function: $0.function.name,
                startLine: $0.function.startLine, endLine: $0.function.endLine,
                complexity: $0.function.complexity, coverage: $0.coverage, crap: $0.crap)
        }
        let payload = Payload(
            threshold: threshold,
            count: entries.count,
            overThreshold: entries.filter { ($0.crap ?? 0) > threshold }.count,
            functions: rows
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return (try? String(data: encoder.encode(payload), encoding: .utf8)) ?? "{}"
    }

    private static func pad(_ s: String, _ width: Int) -> String {
        s.count >= width ? s + " " : s + String(repeating: " ", count: width - s.count)
    }

    private static func shorten(_ path: String) -> String {
        let parts = path.split(separator: "/")
        return parts.suffix(2).joined(separator: "/")
    }
}
