import Foundation

/// Reads a website without a feed, with a bash script that prints its items.
public struct ScriptReader: Sendable {
    /// An app can have only 256 files open, and a script needs up to 7 of them. When there are too few, swift-subprocess can fail
    /// until the app quits. So at most 8 scripts run at the same time.
    private static let turns = Turns(8)
    private let timeout: TimeInterval
    private let environment: [String: String]

    /// `timeout` is how many seconds a script may run. Less than 1, or NaN, is 1 second, and `.infinity` is no limit.
    public init(timeout: TimeInterval = 60) {
        self.init(timeout: timeout, environment: ProcessInfo.processInfo.environment)
    }

    /// With the environment of another app, for the tests.
    package init(timeout: TimeInterval, environment: [String: String]) {
        self.timeout = timeout
        self.environment = environment
    }

    /// Runs the script, and gives the items that it prints. `url` is the page that the script reads: the script gets it as its first
    /// argument, and it makes relative links absolute. At most 8 scripts run at the same time, and the others wait for their turn.
    public func read(_ script: URL, from url: URL) async throws(ScriptError) -> Feed {
        let result = try await run(script, with: url.absoluteString)
        guard result.exitCode == 0 else {
            let message = result.stderr.trimmingCharacters(in: .whitespacesAndNewlines)
            throw .failed(exitCode: result.exitCode, message: message.isEmpty ? nil : message)
        }
        return try feed(printed: result.stdout, from: url)
    }

    private func run(_ script: URL, with address: String) async throws(ScriptError) -> CommandResult {
        var environment = environment
        // An app that was opened from the Finder doesn't know Homebrew's folders. On macOS 14, `jq` comes from there.
        environment["PATH", default: "/usr/bin:/bin:/usr/sbin:/sbin"] += ":/opt/homebrew/bin:/usr/local/bin"
        // Nor does it have a language, and without one, bash and `cut -c` cut an "é" in half.
        if ["LC_ALL", "LC_CTYPE", "LANG"].allSatisfy({ environment[$0, default: ""].isEmpty }) { environment["LC_CTYPE"] = "UTF-8" }
        let command = Command(
            executable: "/bin/bash", arguments: [script.path(percentEncoded: false), address], environment: environment,
            folder: script.deletingLastPathComponent(), timeout: timeout
        )
        do {
            return try await Self.turns.take { try await ProcessRunner().run(command) }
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
    /// As in a shell, 126 means that it can't be started, 127 that it or a program in it isn't there, and 128 plus a number that a signal
    /// with this number ended it.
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
