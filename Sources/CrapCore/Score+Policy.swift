/// Apply the missing-coverage policy and compute CRAP for each function,
/// returning entries sorted by CRAP descending. `.skip` drops missing-coverage
/// functions entirely. The entry's `coverage` retains the *measured* value
/// (nil if missing) for display, while `crap` uses the policy-substituted value.
public func score(_ merged: [MergedFunction], missing: MissingPolicy) -> [CrapEntry] {
    var entries: [CrapEntry] = []
    for item in merged {
        let effectiveCoverage: Double
        if let measured = item.coverage {
            effectiveCoverage = measured
        } else {
            switch missing {
            case .pessimistic: effectiveCoverage = 0.0
            case .optimistic: effectiveCoverage = 1.0
            case .skip: continue
            }
        }
        let value = crap(complexity: item.function.complexity, coverage: effectiveCoverage)
        entries.append(CrapEntry(function: item.function, coverage: item.coverage, crap: value))
    }
    return entries.sorted { ($0.crap ?? -1) > ($1.crap ?? -1) }
}

/// True if any entry's CRAP exceeds the threshold — the CI gate condition.
public func exceedsThreshold(_ entries: [CrapEntry], threshold: Double) -> Bool {
    entries.contains { ($0.crap ?? 0) > threshold }
}
