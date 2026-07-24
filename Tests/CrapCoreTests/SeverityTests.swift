import Testing
@testable import CrapCore

@Suite("CRAP severity bands")
struct SeverityTests {
    @Test("classifies each band relative to the threshold", arguments: [
        (10.0, "trivial"),   // <= 25
        (40.0, "low"),       // <= 50
        (80.0, "watch"),     // <= 100
        (200.0, "high"),     // <= 300
        (800.0, "severe"),   // <= 1000
        (2000.0, "critical"),
    ])
    func bands(crap: Double, expected: String) {
        #expect(severity(forCrap: crap, threshold: 100) == expected)
    }
}
