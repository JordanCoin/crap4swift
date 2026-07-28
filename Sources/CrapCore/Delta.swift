import Foundation

/// Baseline comparison: read a prior `--format json` report and detect *regressions*
/// — functions whose CRAP got worse. Lets a team gate on "don't make it worse" without
/// first paying down all existing debt (the absolute `--threshold` gate is separate).
public enum Baseline {
    /// Parse a saved `--format json` report into `functionKey → crap`.
    public static func parse(_ data: Data) throws -> [String: Double] {
        let report: Report
        do {
            report = try JSONDecoder().decode(Report.self, from: data)
        } catch {
            throw CoverageError.decodingFailed("baseline json: \(error)")
        }
        var map: [String: Double] = [:]
        for fn in report.functions where fn.crap != nil {
            map[key(file: fn.file, function: fn.function)] = fn.crap
        }
        return map
    }

    /// Stable identity across commits: line numbers shift and absolute paths differ
    /// between machines, so key on the last two path components + the function name.
    public static func key(file: String, function: String) -> String {
        let tail = file.split(separator: "/").suffix(2).joined(separator: "/")
        return "\(tail)#\(function)"
    }

    private struct Report: Decodable {
        let functions: [Fn]
        struct Fn: Decodable { let file: String; let function: String; let crap: Double? }
    }
}

public struct DeltaReport: Equatable {
    public struct Item: Equatable {
        public let function: FunctionCC
        public let crap: Double
        public let baselineCrap: Double?
        public let delta: Double?        // nil = new function (no baseline)
        public let isRegression: Bool
    }

    public let items: [Item]
    public var regressions: [Item] { items.filter(\.isRegression) }
    public var hasRegression: Bool { !regressions.isEmpty }

    /// Compare current entries to a baseline map. A regression is an *existing*
    /// function whose CRAP rose by more than `epsilon`. New functions aren't
    /// regressions here (the absolute threshold gate handles those).
    public static func build(current: [CrapEntry], baseline: [String: Double], epsilon: Double = 0.01) -> DeltaReport {
        let items = current.map { entry -> Item in
            let crap = entry.crap ?? 0
            let base = baseline[Baseline.key(file: entry.function.file, function: entry.function.name)]
            let delta = base.map { crap - $0 }
            let isRegression = (delta ?? 0) > epsilon
            return Item(function: entry.function, crap: crap, baselineCrap: base, delta: delta, isRegression: isRegression)
        }
        return DeltaReport(items: items)
    }
}
