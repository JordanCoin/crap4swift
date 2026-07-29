import Foundation

/// Discovers `.swift` files under the given roots, honoring exclude substrings.
/// Pulled out of the CLI so it's unit-testable against a real temp directory.
public enum SourceFiles {
    public static func discover(paths: [String], excludes: [String]) -> [URL] {
        paths.flatMap { under(root: $0, excludes: excludes) }
    }

    static func under(root: String, excludes: [String]) -> [URL] {
        let fm = FileManager.default
        var isDir: ObjCBool = false
        guard fm.fileExists(atPath: root, isDirectory: &isDir) else { return [] }
        let url = URL(fileURLWithPath: root)
        if !isDir.boolValue {
            return root.hasSuffix(".swift") ? [url] : []
        }
        guard let enumerator = fm.enumerator(at: url, includingPropertiesForKeys: nil) else { return [] }
        var result: [URL] = []
        for case let file as URL in enumerator where file.pathExtension == "swift" {
            if excludes.contains(where: { file.path.contains($0) }) { continue }
            result.append(file)
        }
        return result
    }
}
