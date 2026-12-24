import AtomFeed
import Foundation
import Testing

private let rss = #"<?xml version="1.0"?><rss version="2.0"><channel><title>News</title></channel></rss>"#
private let json = #"{"version": "1.1"}"#
private let wrapped = #"<wrapper><feed xmlns="http://www.w3.org/2005/Atom"/></wrapper>"#

@Suite struct FormatTests {
    private let reader = AtomReader()

    @Test(arguments: [
        (#"<feed xmlns="http://www.w3.org/2005/Atom"/>"#, true), (#"<a:feed xmlns:a="http://www.w3.org/2005/Atom"/>"#, true),
        (#"<?xml version="1.0"?><feed xmlns="http://www.w3.org/2005/Atom"><title>Cut o"#, true),
        ("<feed/>", false), (#"<entry xmlns="http://www.w3.org/2005/Atom"/>"#, false), (wrapped, false), (rss, false), ("<html/>", false),
        (#"<rdf:RDF xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#"/>"#, false), (json, false), ("", false),
    ])
    func canReadLooksAtTheRootOnly(text: String, canRead: Bool) {
        #expect(reader.canRead(Data(text.utf8)) == canRead)
    }

    @Test(arguments: [rss, "<html><br></html>", json, "", "<feed><br></feed>", wrapped])
    func anotherFormatIsTheWrongFormat(text: String) {
        #expect(throws: FeedError.wrongFormat) { try reader.read(Data(text.utf8), from: address) }
    }

    @Test(arguments: [("", 4), ("\n\n", 6)])
    func brokenXMLSaysTheLine(inFront: String, line: Int) {
        let text = """
            <?xml version="1.0"?>
            <feed xmlns="http://www.w3.org/2005/Atom">
            <entry><title>One</title></entry>
            <entry><title>Two</entry>
            </feed>
            """
        #expect(throws: FeedError.brokenXML(line: line)) { try reader.read(Data((inFront + text).utf8), from: address) }
    }

    @Test(arguments: ["\n", " \r\n\t", "\u{FEFF}", "\u{FEFF}\n"])
    func blankSpaceBeforeTheDeclarationIsSkipped(inFront: String) throws {
        let data = Data(inFront.utf8) + atom("<title>News</title>")
        #expect(reader.canRead(data))
        #expect(try reader.read(data, from: address).title == "News")
    }

    @Test func otherEncodingsAreRead() throws {
        let start = #"<?xml version="1.0" encoding="ISO-8859-1"?><feed xmlns="http://www.w3.org/2005/Atom"><title>caf"#
        let data = Data(start.utf8) + [0xE9] + Data("</title></feed>".utf8)
        #expect(try reader.read(data, from: address).title == "café")
    }

    @Test func entitiesOfAFileAreNotLoaded() throws {
        let file = FileManager.default.temporaryDirectory.appending(path: "AtomFeedTests-\(UUID().uuidString).txt")
        // XMLParser loses the text of an entity up to the first `&`, so the word alone would be missing even from a loaded file.
        try Data("A &amp; SECRET".utf8).write(to: file)
        defer { try? FileManager.default.removeItem(at: file) }
        let text = """
            <!DOCTYPE feed [<!ENTITY file SYSTEM "\(file.absoluteString)">]>
            <feed xmlns="http://www.w3.org/2005/Atom">
                <title>News &file;</title><entry><id>1</id><summary>Short &file;</summary></entry>
            </feed>
            """
        let feed = try reader.read(Data(text.utf8), from: address)
        #expect(feed.title == "News")
        #expect(!String(describing: feed).contains("SECRET"))
    }

    @Test(.timeLimit(.minutes(1))) func entitiesWithoutEndFailFast() {
        let levels = (1...10).map { level in
            #"<!ENTITY e\#(level) "\#(String(repeating: "&e\(level - 1);", count: 10))">"#
        }
        let text = #"<!DOCTYPE feed [<!ENTITY e0 "ha">\#(levels.joined())]>"#
            + #"<feed xmlns="http://www.w3.org/2005/Atom"><title>&e10;</title></feed>"#
        #expect(throws: FeedError.brokenXML(line: 1)) { try reader.read(Data(text.utf8), from: address) }
    }
}
