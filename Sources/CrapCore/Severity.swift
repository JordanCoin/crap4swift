import Foundation

/// Human-readable severity band for a CRAP score, relative to a threshold.
/// (Deliberately shipped without tests to demonstrate crap4swift flagging it.)
public func severity(forCrap crap: Double, threshold: Double) -> String {
    if crap <= threshold * 0.25 { return "trivial" }
    if crap <= threshold * 0.5 { return "low" }
    if crap <= threshold { return "watch" }
    if crap <= threshold * 3 { return "high" }
    if crap <= threshold * 10 { return "severe" }
    return "critical"
}
