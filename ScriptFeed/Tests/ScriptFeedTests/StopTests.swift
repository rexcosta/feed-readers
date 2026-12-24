import Foundation
import Testing
import ScriptFeed

/// Starts a program that goes on for a minute, and writes its number to the file "pid".
private let program = "sleep 60 >/dev/null 2>&1 & echo $! > pid"

@Suite(.timeLimit(.minutes(1))) struct StopTests {
    @Test func aSlowScriptIsStoppedWithTheProgramsItStarted() async throws {
        let script = try Script("\(program); wait")
        await #expect(throws: ScriptError.timedOut) { try await script.read(timeout: 1) }
        #expect(try await ends(script.processID()))
    }

    /// Also when the script closed its outputs, and so looks as if it had ended.
    @Test(arguments: ["", "exec >/dev/null 2>&1;"])
    func aProgramThatRefusesToStopIsStoppedWithItsScript(closing: String) async throws {
        let script = try Script("(trap '' TERM; exec sleep 60) >/dev/null 2>&1 & echo $! > pid; \(closing) wait")
        await #expect(throws: ScriptError.timedOut) { try await script.read(timeout: 1) }
        #expect(try await ends(script.processID()))
    }

    @Test(arguments: [0.2, 0, -5, .nan, -.infinity] as [TimeInterval])
    func aTimeLimitUnderOneSecondIsOneSecond(timeout: TimeInterval) async throws {
        let script = try Script("exec sleep 5"), start = ContinuousClock.now
        await #expect(throws: ScriptError.timedOut) { try await script.read(timeout: timeout) }
        #expect(ContinuousClock.now - start >= .milliseconds(950))
    }

    @Test func withoutALimitAScriptCanFinish() async throws {
        #expect(try await Script(#"echo '{"title":"One"}'"#).read(timeout: .infinity).items.count == 1)
    }

    /// `yes` prints fast. A loop with `echo` takes seconds to reach the limit.
    @Test(arguments: ["", ">&2"], ["", "trap '' TERM"])
    func aScriptThatPrintsWithoutEndIsStopped(redirect: String, trap: String) async throws {
        let script = try Script("\(trap)\n\(program)\nyes 'again and again' \(redirect)")
        await #expect(throws: ScriptError.tooLarge) { try await script.read() }
        #expect(try await ends(script.processID()))
    }

    @Test(arguments: [(10_000_000, true), (10_000_001, false)])
    func tenMegabytesAreTheLimit(size: Int, fits: Bool) async throws {
        var output = Data(#"{"title":"One"}"#.utf8)
        output.append(Data(repeating: UInt8(ascii: " "), count: size - output.count))
        let script = try Script("cat output", files: ["output": output])
        if fits {
            #expect(try await script.read().items.count == 1)
        } else {
            await #expect(throws: ScriptError.tooLarge) { try await script.read() }
        }
    }

    @Test(arguments: [30, .infinity] as [TimeInterval])
    func aScriptIsStoppedWhenItsTaskIsCancelled(timeout: TimeInterval) async throws {
        let script = try Script("\(program); wait")
        let task = Task { try await script.read(timeout: timeout) }
        let process = try await script.processID()
        task.cancel()
        await #expect(throws: ScriptError.cancelled) { try await task.value }
        #expect(try await ends(process))
    }

    @Test func aTaskThatIsCancelledAlreadyRunsNothing() async throws {
        // A script without a folder can't be started. Without a time limit, only the script itself can end this.
        let script = URL(filePath: "/no/such/folder/script.sh")
        let task = Task {
            while !Task.isCancelled { await Task.yield() }
            return try await ScriptReader(timeout: .infinity).read(script, from: address)
        }
        task.cancel()
        await #expect(throws: ScriptError.cancelled) { try await task.value }
    }

    @Test(arguments: [("wait", 1, .timedOut), ("yes", 30, .tooLarge)] as [(String, TimeInterval, ScriptError)])
    func aStoppedScriptHasTimeToCleanUp(work: String, timeout: TimeInterval, error: ScriptError) async throws {
        let script = try Script("trap 'sleep 0.5; echo > cleaned; exit' TERM; \(program); \(work)")
        await #expect(throws: error) { try await script.read(timeout: timeout) }
        #expect(script.text(of: "cleaned") != nil)
    }

    @Test func aProgramThatIsLeftRunningIsStoppedAndDoesNotHoldUpTheItems() async throws {
        let script = try Script(#"sleep 60 & echo $! > pid; echo '{"title":"One"}'"#), start = ContinuousClock.now
        #expect(try await script.read().items.count == 1)
        #expect(ContinuousClock.now - start < .seconds(20))
        #expect(try await ends(script.processID()))
    }
}
