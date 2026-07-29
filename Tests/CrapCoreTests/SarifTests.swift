import Testing
import Foundation
@testable import CrapCore

@Suite("SARIF output")
struct SarifTests {
    let over = CrapEntry(
        function: FunctionCC(file: "/repo/Sources/App/Pay.swift", name: "risky", startLine: 5, endLine: 20, complexity: 15),
        coverage: 0.0, crap: 240
    )
    let under = CrapEntry(
        function: FunctionCC(file: "/repo/Sources/App/Pay.swift", name: "safe", startLine: 30, endLine: 33, complexity: 2),
        coverage: 1.0, crap: 2
    )

    @Test("only over-threshold functions become results")
    func onlyOverThreshold() throws {
        let json = Sarif.jsonString(entries: [over, under], threshold: 30)
        let obj = try #require(try JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any])
        #expect(obj["version"] as? String == "2.1.0")
        let runs = try #require(obj["runs"] as? [[String: Any]])
        let results = try #require(runs[0]["results"] as? [[String: Any]])
        #expect(results.count == 1)
    }

    @Test("result carries rule, level, region, and metric properties")
    func resultShape() throws {
        let json = Sarif.jsonString(entries: [over], threshold: 30)
        let obj = try JSONSerialization.jsonObject(with: Data(json.utf8)) as! [String: Any]
        let result = ((obj["runs"] as! [[String: Any]])[0]["results"] as! [[String: Any]])[0]
        #expect(result["ruleId"] as? String == "crap-over-threshold")
        #expect(result["level"] as? String == "warning")
        let region = ((result["locations"] as! [[String: Any]])[0]["physicalLocation"] as! [String: Any])["region"] as! [String: Any]
        #expect(region["startLine"] as? Int == 5)
        let uri = ((result["locations"] as! [[String: Any]])[0]["physicalLocation"] as! [String: Any])["artifactLocation"] as! [String: Any]
        #expect(uri["uri"] as? String == "Sources/App/Pay.swift")   // repo-relative
        let props = result["properties"] as! [String: Any]
        #expect(props["crap"] as? Double == 240)
        #expect(props["complexity"] as? Int == 15)
    }

    @Test("no over-threshold functions → empty results, still valid SARIF")
    func emptyResults() throws {
        let json = Sarif.jsonString(entries: [under], threshold: 30)
        let obj = try JSONSerialization.jsonObject(with: Data(json.utf8)) as! [String: Any]
        let results = ((obj["runs"] as! [[String: Any]])[0]["results"] as! [[String: Any]])
        #expect(results.isEmpty)
        #expect(obj["$schema"] as? String != nil)
    }
}
