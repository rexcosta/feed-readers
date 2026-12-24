import Foundation
import Network

/// The pages of the site, by their paths. Any other path is a page that is gone.
private let pages = [
    "/news": """
        <!DOCTYPE html>
        <html><head><meta charset="utf-8"><title>Example News</title></head><body><main>
        <article>
          <h2><a href="/news/one?ref=list&amp;n=1">Tom &amp; "co" open a <em>shop</em></a></h2>
          <time datetime="2026-12-18">18 December 2026</time>
        </article>
        <article>
          <h2><a href="/news/two">Café Zwei</a></h2>
          <time datetime="2026-12-17T09:30:00+01:00">Yesterday</time>
        </article>
        </main></body></html>
        """,
    "/api/posts": #"""
        {"posts": [
          {"id": 1, "title": "Tom & \"co\" open a shop", "url": "/news/one?ref=list&n=1", "date": "2026-12-18"},
          {"id": 2, "title": "Café Zwei", "url": "/news/two", "date": "2026-12-17T09:30:00+01:00"}
        ]}
        """#,
    "/without-charset": """
        <!DOCTYPE html>
        <html><head><title>Exämple News</title></head><body>
        <article><h2><a href="/news/two">Café Zwei</a></h2></article>
        </body></html>
        """,
    "/new-design": "<!DOCTYPE html><html><body><main><section>A new design</section></main></body></html>",
]

/// A made-up website on this Mac, for scripts that read one with `curl`.
final class Site: Sendable {
    private let listener: NWListener

    init() async throws {
        let parameters = NWParameters.tcp
        parameters.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: .any)
        listener = try NWListener(using: parameters)
        listener.newConnectionHandler = answer

        let (states, continuation) = AsyncStream.makeStream(of: NWListener.State.self)
        listener.stateUpdateHandler = { continuation.yield($0) }
        listener.start(queue: .global())
        for await state in states {
            if case .ready = state { break }
            if case .failed(let error) = state { throw error }
        }
    }

    deinit { listener.cancel() }

    func page(_ path: String) -> URL { URL(string: "http://127.0.0.1:\(listener.port!.rawValue)\(path)")! }
}

/// Reads a request, such as "GET /news HTTP/1.1", and sends the page. `/slow` never gets an answer.
private func answer(_ connection: NWConnection) {
    connection.start(queue: .global())
    connection.receive(minimumIncompleteLength: 1, maximumLength: 10_000) { request, _, _, _ in
        let words = String(decoding: request ?? Data(), as: UTF8.self).split(separator: " ")
        let path = words.count > 1 ? String(words[1]) : ""
        if path == "/slow" {
            // Waits until the other side goes. A connection that nobody uses any more would close at once.
            connection.receive(minimumIncompleteLength: 1, maximumLength: 1) { _, _, _, _ in connection.cancel() }
            return
        }
        let page = pages[path]
        let answer = """
            HTTP/1.1 \(page == nil ? "404 Not Found" : "200 OK")\r
            Content-Length: \((page ?? "").utf8.count)\r
            Connection: close\r
            \r
            \(page ?? "")
            """
        connection.send(content: Data(answer.utf8), completion: .contentProcessed { _ in connection.cancel() })
    }
}
