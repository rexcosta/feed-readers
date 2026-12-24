import Foundation

/// Reads a website without a feed, with a bash script that prints its items.
public struct ScriptReader: Sendable {
    private let timeout: TimeInterval

    /// `timeout` is how many seconds a script may run. Less than 1, or NaN, is 1 second, and `.infinity` is no limit.
    public init(timeout: TimeInterval = 60) { self.timeout = timeout }

    /// Runs the script, and gives the items that it prints. `url` is the page that the script reads: the script gets it as its first
    /// argument, and it makes relative links absolute.
    public func read(_ script: URL, from url: URL) async throws(ScriptError) -> Feed {
        let result = try await run(script, with: url.absoluteString)
        guard result.exitCode == 0 else {
            let message = result.stderr.trimmingCharacters(in: .whitespacesAndNewlines)
            throw .failed(exitCode: result.exitCode, message: message.isEmpty ? nil : message)
        }
        return try feed(printed: result.stdout, from: url)
    }

    private func run(_ script: URL, with address: String) async throws(ScriptError) -> CommandResult {
        // An app that was opened from the Finder doesn't know Homebrew's folders. On macOS 14, `jq` comes from there.
        let path = ProcessInfo.processInfo.environment["PATH"] ?? "/usr/bin:/bin:/usr/sbin:/sbin"
        let command = Command(
            executable: "/bin/bash", arguments: [script.path(percentEncoded: false), address],
            environment: ["PATH": "\(path):/opt/homebrew/bin:/usr/local/bin"], folder: script.deletingLastPathComponent(), timeout: timeout
        )
        do {
            return try await ProcessRunner().run(command)
        } catch CommandError.timedOut {
            throw .timedOut
        } catch CommandError.tooLarge {
            throw .tooLarge
        } catch is CancellationError {
            throw .cancelled
        } catch {
            // 126 is what a shell gives for a command that it can't start.
            throw .failed(exitCode: 126, message: error.localizedDescription)
        }
    }
}

/// Why a script gave no feed.
public enum ScriptError: Error, Hashable, Sendable {
    /// The script ended with this exit code, and not with 0. The message is what it wrote to standard error, or nil when it wrote nothing.
    case failed(exitCode: Int32, message: String?)
    /// The script printed something, but no item.
    case wrongFormat
    /// The script took too long.
    case timedOut
    /// The script printed too much.
    case tooLarge
    /// The task was cancelled.
    case cancelled
}
