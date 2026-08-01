import Testing
import Foundation
@testable import CrapCore

@Suite("Shields badge output")
struct ShieldsTests {
    func entry(_ crap: Double) -> CrapEntry {
        CrapEntry(function: FunctionCC(file: "A", name: "f", startLine: 1, endLine: 2, complexity: 3), coverage: 0, crap: crap)
    }

    @Test("green + valid endpoint schema when nothing is over threshold")
    func clean() throws {
        let obj = try decode(Shields.json(entries: [entry(5)], threshold: 30))
        #expect(obj["schemaVersion"] as? Int == 1)
        #expect(obj["label"] as? String == "crap4swift")
        #expect(obj["message"] as? String == "0 over threshold")
        #expect(obj["color"] as? String == "brightgreen")
    }

    @Test("yellow for a few over threshold")
    func few() throws {
        let obj = try decode(Shields.json(entries: [entry(100), entry(50)], threshold: 30))
        #expect(obj["message"] as? String == "2 over threshold")
        #expect(obj["color"] as? String == "yellow")
    }

    @Test("red for many over threshold")
    func many() throws {
        let obj = try decode(Shields.json(entries: (0..<5).map { _ in entry(100) }, threshold: 30))
        #expect(obj["color"] as? String == "red")
    }

    private func decode(_ s: String) throws -> [String: Any] {
        try #require(try JSONSerialization.jsonObject(with: Data(s.utf8)) as? [String: Any])
    }
}
