import Foundation

/// A shields.io [endpoint badge](https://shields.io/badges/endpoint-badge) payload —
/// so crap4swift can generate its own status badge in CI. Green when nothing is over
/// threshold, yellow for a few, red for many.
public enum Shields {
    public static func json(entries: [CrapEntry], threshold: Double) -> String {
        let over = entries.filter { ($0.crap ?? 0) > threshold }.count
        let message = over == 0 ? "0 over threshold" : "\(over) over threshold"
        let color: String
        switch over {
        case 0: color = "brightgreen"
        case 1...3: color = "yellow"
        default: color = "red"
        }
        let badge = Badge(label: "crap4swift", message: message, color: color)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return (try? String(decoding: encoder.encode(badge), as: UTF8.self)) ?? "{}"
    }

    struct Badge: Encodable {
        let schemaVersion = 1
        let label: String
        let message: String
        let color: String
    }
}
