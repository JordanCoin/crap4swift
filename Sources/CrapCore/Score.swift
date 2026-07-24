/// The CRAP metric for a single function.
///
///     CRAP(cc, cov) = cc² · (1 − cov)³ + cc
///
/// `coverage` is a fraction in `0...1`; values outside are clamped.
/// At full coverage this collapses to `cc`; at zero coverage to `cc² + cc`.
public func crap(complexity cc: Int, coverage rawCoverage: Double) -> Double {
    let cov = min(1.0, max(0.0, rawCoverage))
    let c = Double(cc)
    let uncovered = 1.0 - cov
    return c * c * (uncovered * uncovered * uncovered) + c
}
