import Foundation
import Testing
import ScriptFeed

let address = URL(string: "https://example.com/news")!

func at(_ text: String) -> Date { try! Date(text, strategy: .iso8601) }

/// A script in a folder of its own, which is deleted with it.
final class Script: Sendable {
    let file: URL
    /// Its path has a space, as many folders on a Mac do.
    private let folder = FileManager.default.temporaryDirectory.appending(path: "ScriptFeedTests \(UUID())", directoryHint: .isDirectory)

    /// The files go next to the script, by their names.
    init(_ text: String, files: [String: Data] = [:]) throws {
        file = folder.appending(path: "script.sh")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data(text.utf8).write(to: file)
        for (name, data) in files { try data.write(to: folder.appending(path: name)) }
    }

    deinit { try? FileManager.default.removeItem(at: folder) }

    func read(from url: URL = address, timeout: TimeInterval = 30) async throws(ScriptError) -> Feed {
        try await ScriptReader(timeout: timeout).read(file, from: url)
    }

    /// What a file next to the script says. Nil when there is none.
    func text(of name: String) -> String? { try? String(contentsOf: folder.appending(path: name), encoding: .utf8) }

    /// The process that the script writes to the file "pid", as soon as it is there.
    func processID() async throws -> pid_t {
        let end = ContinuousClock.now + .seconds(10)
        while ContinuousClock.now < end {
            // The line feed comes last, so the number before it is complete.
            if let line = text(of: "pid"), line.hasSuffix("\n"), let process = pid_t(line.dropLast()) { return process }
            try await Task.sleep(for: .milliseconds(10))
        }
        throw CocoaError(.fileReadNoSuchFile)
    }
}

/// Whether the process is gone within 5 seconds. One that isn't is ended here, so that no test leaves anything running.
func ends(_ process: pid_t) async throws -> Bool {
    let end = ContinuousClock.now + .seconds(5)
    while kill(process, 0) == 0 {
        guard ContinuousClock.now < end else {
            kill(process, SIGKILL)
            return false
        }
        try await Task.sleep(for: .milliseconds(10))
    }
    return true
}
