import Foundation
import Testing
import ScriptFeed

/// A script from the README, as it is there: 0 reads HTML, and 1 a JSON API. They are its `bash` blocks that start with `#!/bin/bash`.
private func readmeScript(_ number: Int) throws -> Script {
    let readme = URL(filePath: #filePath).appending(path: "../../../../README.md").standardizedFileURL
    let scripts = try String(contentsOf: readme, encoding: .utf8).matches(of: /```bash\n(#!\/bin\/bash\n.*?)```/.dotMatchesNewlines())
    try #require(scripts.count == 2)
    return try Script(String(scripts[number].1))
}

@Suite(.timeLimit(.minutes(1))) struct SiteTests {
    @Test(arguments: [(0, "/news"), (1, "/api/posts")])
    func theScriptsOfTheReadmeReadTheNews(script: Int, path: String) async throws {
        let site = try await Site()
        let feed = try await readmeScript(script).read(from: site.page(path))
        #expect(feed.website == site.page(path))
        #expect(feed.items.map(\.title) == [#"Tom & "co" open a shop"#, "Café Zwei"])
        #expect(feed.items.map(\.link) == [site.page("/news/one?ref=list&n=1"), site.page("/news/two")])
        #expect(feed.items.map(\.publishedAt) == [at("2026-12-18T00:00:00Z"), at("2026-12-17T08:30:00Z")])
    }

    /// `xmllint` would take such a page for Latin-1.
    @Test func aPageThatDoesNotSayItsCharsetIsReadAsUTF8() async throws {
        let site = try await Site()
        #expect(try await readmeScript(0).read(from: site.page("/without-charset")).items.map(\.title) == ["Café Zwei"])
    }

    @Test(arguments: [0, 1]) func aPageThatIsGoneGivesTheWordsOfCurl(script: Int) async throws {
        let site = try await Site(), script = try readmeScript(script)
        let error = await #expect(throws: ScriptError.self) { try await script.read(from: site.page("/gone")) }
        guard case .failed(22, let message?) = error else { Issue.record("\(String(describing: error))"); return }
        #expect(message.contains("404"))
    }

    @Test func aNewDesignIsNotAPageWithoutNews() async throws {
        let site = try await Site(), script = try readmeScript(0)
        await #expect(throws: ScriptError.failed(exitCode: 1, message: "Found no articles on the page")) {
            try await script.read(from: site.page("/new-design"))
        }
    }

    @Test func aPageThatNeverAnswersRunsOutOfTime() async throws {
        let site = try await Site(), script = try readmeScript(0)
        await #expect(throws: ScriptError.timedOut) { try await script.read(from: site.page("/slow"), timeout: 1) }
    }
}
