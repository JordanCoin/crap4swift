import Foundation

/// A source of normalized per-line coverage. Both the SPM/llvm-cov path and the
/// Xcode/xccov path conform, so the rest of the pipeline never learns which was used.
public protocol CoverageSource {
    func load() throws -> [FileCoverage]
}

/// Errors surfaced while acquiring or decoding coverage.
public enum CoverageError: Error, Equatable {
    case decodingFailed(String)
    case noData
}
