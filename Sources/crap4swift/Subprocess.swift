import Foundation
import Dispatch

/// Deadlock-proof process helpers, hardened by the Linux bugs we hit:
///  - wait via `terminationHandler` + semaphore, never `waitUntilExit()`
///    (which hangs on Linux even after the child exits);
///  - capture stdout to a temp file, never a `Pipe`
///    (SwiftPM/child processes keep the pipe write-end open → EOF never arrives).
/// Commands are launched through `/usr/bin/env` so they resolve on macOS and Linux.
enum Subprocess {
    /// Run showing live output. Returns exit status. `stdoutToStderr` sends the
    /// child's stdout to our stderr so our own stdout stays a clean report channel
    /// (an agent parsing `--format review` JSON must not see build noise).
    @discardableResult
    static func stream(_ command: String, _ args: [String], in dir: String? = nil, stdoutToStderr: Bool = false) -> Int32 {
        let process = make(command, args, in: dir)
        if stdoutToStderr { process.standardOutput = FileHandle.standardError }
        return waitForExit(process)
    }

    /// Run capturing stdout (to a temp file, not a pipe). Returns (stdout, exit status).
    static func capture(_ command: String, _ args: [String], in dir: String? = nil) -> (out: String, exit: Int32) {
        let tmp = FileManager.default.temporaryDirectory
            .appendingPathComponent("crap4swift-\(UUID().uuidString).out")
        FileManager.default.createFile(atPath: tmp.path, contents: nil)
        guard let handle = try? FileHandle(forWritingTo: tmp) else { return ("", -1) }

        let process = make(command, args, in: dir)
        process.standardOutput = handle
        let exit = waitForExit(process)
        try? handle.close()

        let out = (try? String(contentsOf: tmp, encoding: .utf8)) ?? ""
        try? FileManager.default.removeItem(at: tmp)
        return (out, exit)
    }

    private static func make(_ command: String, _ args: [String], in dir: String?) -> Process {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        process.arguments = [command] + args
        if let dir { process.currentDirectoryURL = URL(fileURLWithPath: dir) }
        return process
    }

    private static func waitForExit(_ process: Process) -> Int32 {
        let done = DispatchSemaphore(value: 0)
        process.terminationHandler = { _ in done.signal() }
        do { try process.run() } catch { return -1 }
        done.wait()
        return process.terminationStatus
    }
}
