// From firebase-wrapper. New here: the limit for how much a command prints, and the stop for what it leaves running.
import Foundation
import Subprocess
import System

/// A command to run, and where.
struct Command {
    var executable: String
    var arguments: [String]
    /// All of it. Nothing else comes from the app.
    var environment: [String: String]
    var folder: URL
    var timeout: TimeInterval
}

struct CommandResult {
    var exitCode: Int32
    var stdout: Data
    var stderr: String
}

enum CommandError: Error {
    case timedOut
    /// One of the two outputs has more than `mostBytes`.
    case tooLarge
}

/// How much a command can print, and how much it can write to standard error.
private let mostBytes = 10_000_000

extension TimeInterval {
    /// A time limit of at least 1 second. A shorter one, 0, a negative one or NaN becomes 1 second: it would end a
    /// command at once, never end it, or crash. `.infinity` stays: no limit.
    fileprivate var asTimeLimit: TimeInterval { self >= 1 ? self : 1 }
}

/// Runs a command with swift-subprocess.
///
/// Each command starts in a session of its own, without the app's terminal: a program that would ask the person
/// something there fails at once instead of waiting. A command that is cancelled, runs out of time or prints too much is
/// stopped with the programs it started, which get 2 seconds to clean up. A program that still runs when its command ends
/// gets SIGTERM. A time limit under 1 second, or NaN, is 1 second, and `.infinity` means no limit.
struct ProcessRunner {
    /// About 30 years: longer timeouts never end.
    private static let longestTimeout: TimeInterval = 1e9
    /// How long a stopped command and the programs it started can go on after SIGTERM.
    private static let timeToCleanUp: Duration = .seconds(2)

    func run(_ command: Command) async throws -> CommandResult {
        let timeout = command.timeout.asTimeLimit
        return try await withThrowingTaskGroup(of: CommandResult?.self) { group in
            group.addTask { try await launch(command) }
            // `Task.sleep` crashes on a timeout too long to count, such as `.infinity`: that one never ends.
            if timeout < Self.longestTimeout {
                group.addTask {
                    try await Task.sleep(for: .seconds(timeout))
                    return nil  // The time is up.
                }
            }
            // The first to finish wins, and the other is cancelled: a cancelled command is stopped.
            defer { group.cancelAll() }

            guard let result = try await group.next() ?? nil else { throw CommandError.timedOut }
            return result
        }
    }

    private func launch(_ command: Command) async throws -> CommandResult {
        // A task cancelled before the command starts runs nothing.
        try Task.checkCancellation()

        var environment: [Environment.Key: String] = [:]
        for (name, value) in command.environment {
            // Only the signature of `init?(rawValue:)` can fail: any name makes a key.
            environment[Environment.Key(rawValue: name)!] = value
        }

        var options = PlatformOptions()
        // A session of its own has no terminal: opening /dev/tty fails ("Device not configured").
        options.createSession = true
        // A cancelled command gets SIGTERM, and SIGKILL if it still runs 2 seconds later. In a session of its own, it
        // leads its own process group, so the programs it started (`curl`, `jq`) get them too.
        options.teardownSequence = [.gracefulShutDown(toProcessGroup: true, allowedDurationToNextStep: Self.timeToCleanUp)]

        do {
            let result = try await Subprocess.run(
                .path(FilePath(command.executable)), arguments: Arguments(command.arguments), environment: .custom(environment),
                workingDirectory: FilePath(command.folder.path(percentEncoded: false)), platformOptions: options,
                input: .none, output: .sequence, error: .sequence
            ) { execution in
                let process = execution.processIdentifier.value
                do {
                    // Both pipes are read at once: a full pipe nobody reads would block the process. The first that fails
                    // ends both, so too many errors are noticed at once, and not when the output ends.
                    let printed = try await withThrowingTaskGroup(of: (isOutput: Bool, data: Data).self) { group in
                        group.addTask { (true, try await execution.standardOutput.collect()) }
                        group.addTask { (false, try await execution.standardError.collect()) }
                        var output = Data(), errors = Data()
                        for try await part in group { if part.isOutput { output = part.data } else { errors = part.data } }
                        return (output, errors)
                    }
                    // A command can close its outputs and go on. Until it ends, a stop has to reach its programs too.
                    while Self.isRunning(process) { try await Task.sleep(for: .milliseconds(20)) }
                    // A cancelled command is stopped, and that ends its outputs without an error.
                    try Task.checkCancellation()
                    kill(-process, SIGTERM)
                    return printed
                } catch {
                    // A cancelled command has got its SIGTERM already. One that printed too much hasn't.
                    if !Task.isCancelled { kill(-process, SIGTERM) }
                    await Self.endGroup(of: process)
                    throw error
                }
            }
            let (output, errors) = result.closureResult
            return CommandResult(
                exitCode: result.terminationStatus.code, stdout: output, stderr: String(decoding: errors, as: UTF8.self)
            )
        } catch let error as SubprocessError {
            throw SubprocessFailure(error: error)
        }
    }

    /// Whether the command's own process still runs. This doesn't reap it, because swift-subprocess does.
    private static func isRunning(_ process: pid_t) -> Bool {
        var info = siginfo_t()
        return waitid(P_PID, id_t(process), &info, WEXITED | WNOHANG | WNOWAIT) == 0 && info.si_pid == 0
    }

    /// Waits until no program of a stopped command runs any more, and stops the ones that go on after `timeToCleanUp`.
    /// swift-subprocess sends SIGKILL only when the command itself still runs, and not when only a program of it does.
    /// The command's own process is not reaped yet, so no other group can have its number.
    private static func endGroup(of process: pid_t) async {
        // Not in the cancelled task: there, a sleep ends at once.
        await Task {
            let end = ContinuousClock.now + timeToCleanUp
            // This fails when only the command's own process is left, which has ended.
            while kill(-process, 0) == 0, ContinuousClock.now < end { try? await Task.sleep(for: .milliseconds(20)) }
            kill(-process, SIGKILL)
        }.value
    }
}

/// Says in words what went wrong: for a `SubprocessError`, Foundation shows only its type and a number.
private struct SubprocessFailure: LocalizedError {
    var error: SubprocessError
    var errorDescription: String? { error.description }
}

extension TerminationStatus {
    /// The exit code or, for a command stopped by a signal, 128 and the signal: what a shell gives.
    fileprivate var code: Int32 {
        switch self {
        case .exited(let code): code
        case .signaled(let signal): 128 + signal
        }
    }
}

extension SubprocessOutputSequence {
    /// Reads until the other side closes, or until there is too much: it would fill the app's memory.
    fileprivate func collect() async throws -> Data {
        var data = Data()
        for try await buffer in self {
            buffer.withUnsafeBytes { data.append(contentsOf: $0) }
            guard data.count <= mostBytes else { throw CommandError.tooLarge }
        }
        return data
    }
}
