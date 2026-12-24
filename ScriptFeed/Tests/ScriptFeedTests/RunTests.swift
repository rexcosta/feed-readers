import Foundation
import Testing
import ScriptFeed

@Suite(.timeLimit(.minutes(1))) struct RunTests {
    /// What the reader makes of a script that prints this.
    private func read(printing output: String) async throws -> Feed {
        try await Script("cat output", files: ["output": Data(output.utf8)]).read()
    }

    @Test func theItemsKeepTheirOrder() async throws {
        let script = try Script(#"echo '{"title":"One"}'; echo '{"title":"Two"}'; echo '{"title":"Three"}'"#)
        #expect(try await script.read().items.map(\.title) == ["One", "Two", "Three"])
    }

    /// Quotes and `$( )` wouldn't stay the same in a line for a shell.
    @Test func theAddressIsTheOnlyArgument() async throws {
        let url = URL(string: "https://example.com/two words?a=1&b='2'&c=$(id)")!
        let script = try Script(#"jq -nc --arg title "$# $1" '{$title}'"#)
        #expect(try await script.read(from: url).items.map(\.title) == ["1 https://example.com/two%20words?a=1&b='2'&c=$(id)"])
    }

    @Test func aScriptRunsInItsOwnFolderAndNeedNotBeExecutable() async throws {
        let script = try Script("cat 'next to it'", files: ["next to it": Data(#"{"title":"One"}"#.utf8)])
        #expect(!FileManager.default.isExecutableFile(atPath: script.file.path(percentEncoded: false)))
        #expect(try await script.read().items.map(\.title) == ["One"])
    }

    @Test func aScriptHasTheAppsEnvironmentAndHomebrew() async throws {
        let own = ProcessInfo.processInfo.environment
        let title = try await Script(#"jq -nc --arg title "$PATH $HOME" '{$title}'"#).read().items.first?.title
        #expect(title == "\(own["PATH"]!):/opt/homebrew/bin:/usr/local/bin \(own["HOME"]!)")
    }

    /// The Finder opens an app without Homebrew's folders and without a language, and Terminal has both.
    @Test func aScriptIsTheSameInAnAppFromTheFinder() async throws {
        let reader = ScriptReader(timeout: 30, environment: ["PATH": "/usr/bin:/bin:/usr/sbin:/sbin", "HOME": "/Users/me"])
        let script = try Script(#"jq -nc --arg title "$(cut -c 1-4 <<<Café-Bar) $PATH" '{$title}'"#)
        let titles = try await reader.read(script.file, from: address).items.map(\.title)
        #expect(titles == ["Café /usr/bin:/bin:/usr/sbin:/sbin:/opt/homebrew/bin:/usr/local/bin"])
    }

    @Test func aScriptGetsNoInput() async throws {
        #expect(try await Script(#"cat; echo '{"title":"One"}'"#).read().items.count == 1)
    }

    @Test func manyScriptsRunAtTheSameTime() async throws {
        let script = try Script(#"jq -nc --arg title "$1" '{$title}'"#)
        try await withThrowingTaskGroup(of: Void.self) { group in
            for number in 1...20 {
                let url = URL(string: "https://example.com/\(number)")!
                group.addTask {
                    let items = try await script.read(from: url).items
                    #expect(items.map(\.title) == [url.absoluteString])
                }
            }
            try await group.waitForAll()
        }
    }

    /// An app can open only so many files, and each script needs some of them.
    @Test func noMoreThanEightScriptsRunAtTheSameTime() async throws {
        // Each script prints how many there are.
        let script = try Script(#"mkdir running.$$; sleep 0.2; jq -nc --arg title "$(ls -d running.* | wc -l)" '{$title}'; rmdir running.$$"#)
        let counts = try await withThrowingTaskGroup(of: String?.self) { group in
            for _ in 1...24 { group.addTask { try await script.read().items.first?.title } }
            return try await group.reduce(into: []) { $0.append(Int($1 ?? "") ?? .max) }
        }
        #expect(counts.count == 24)
        #expect(counts.allSatisfy { $0 <= 8 }, "\(counts)")
    }

    @Test func aScriptThatWaitsForItsTurnCanBeCancelled() async throws {
        let turns = Turns(1)
        try await turns.take {
            let second = Task { try await turns.take { Issue.record("It ran without a turn") } }
            try await Task.sleep(for: .milliseconds(100))
            second.cancel()
            await #expect(throws: CancellationError.self) { try await second.value }
        }
    }

    @Test func moreThanAPipeHoldsIsReadFromBothOutputs() async throws {
        let much = String(repeating: "x", count: 300_000)
        let files = ["errors": Data(much.utf8), "output": Data(#"{"title":"\#(much)"}"#.utf8)]
        #expect(try await Script("cat errors >&2; cat output", files: files).read().items.first?.title?.count == 300_000)
    }

    // MARK: What goes wrong

    @Test(arguments: [
        ("echo 'No articles' >&2; exit 3", 3, "No articles"),
        (#"echo '{"title":"One"}'; printf '\n Cut off \n' >&2; exit 4"#, 4, "Cut off"),
        ("exit 1", 1, nil),
        ("kill -KILL $$", 137, nil),
    ] as [(String, Int32, String?)])
    func aScriptThatFailsGivesItsCodeAndItsMessage(text: String, code: Int32, message: String?) async throws {
        let script = try Script(text)
        await #expect(throws: ScriptError.failed(exitCode: code, message: message)) { try await script.read() }
    }

    @Test func aScriptThatIsGoneIsNamed() async throws {
        let script = try Script("")
        try FileManager.default.removeItem(at: script.file)
        let message = "/bin/bash: \(script.file.path(percentEncoded: false)): No such file or directory"
        await #expect(throws: ScriptError.failed(exitCode: 127, message: message)) { try await script.read() }
    }

    @Test func aScriptWhoseFolderIsGoneIsNotStarted() async {
        let script = URL(filePath: "/no/such/script.sh")
        let error = await #expect(throws: ScriptError.self) { try await ScriptReader().read(script, from: address) }
        guard case .failed(126, let message?) = error else { Issue.record("\(String(describing: error))"); return }
        #expect(message.contains("/no/such"))
    }

    @Test(arguments: ["", "echo; echo ' '", "echo 'A warning' >&2"])
    func aScriptThatPrintsNothingGivesNoItems(text: String) async throws {
        #expect(try await Script(text).read() == Feed(website: address))
    }

    /// The fourth is what `jq` prints without `-c`.
    @Test(arguments: ["Loading…", #"{"name":"One"}"#, #"[{"title":"One"}]"#, "{\n  \"title\": \"One\"\n}", "<html></html>"])
    func whatHasNoItemIsTheWrongFormat(output: String) async throws {
        await #expect(throws: ScriptError.wrongFormat) { try await read(printing: output) }
    }

    @Test func linesThatAreNoItemsAreLeftOut() async throws {
        let output = "Loading…\n{\"title\":\"One\"}\r\n{\"title\":\"Cut o\n\n{\"title\":\"Two\"}"
        #expect(try await read(printing: output).items.map(\.title) == ["One", "Two"])
    }
}
