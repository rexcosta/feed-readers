import Foundation
import Testing
import RSSFeed

@Suite struct DateTests {
    @Test(arguments: [
        ("Fri, 18 Dec 2026 10:00:00 GMT", "2026-12-18T10:00:00Z"),
        ("Fri, 18 Dec 2026 10:00:00 PST", "2026-12-18T18:00:00Z"),
        ("Wed, 15 Jul 2026 10:00:00 PDT", "2026-07-15T17:00:00Z"),
        ("Wed, 15 Jul 2026 10:00:00 CEST", "2026-07-15T08:00:00Z"),
        ("Fri, 18 Dec 2026 10:00:00 +0100", "2026-12-18T09:00:00Z"),
        ("18 Dec 2026 10:00 +0000", "2026-12-18T10:00:00Z"),
        ("Fri, 18 Dec 26 10:00:00 GMT", "2026-12-18T10:00:00Z"),
        ("Mon, 18 Dec 2026 10:00:00 GMT", "2026-12-18T10:00:00Z"),
        ("Fri, 18 Dec 2026 10:00:00", "2026-12-18T10:00:00Z"),
        ("2026-12-18T10:00:00+01:00", "2026-12-18T09:00:00Z"),
        ("31 Feb 2026 10:00 GMT", nil),
        ("yesterday", nil),
        (" ", nil),
    ] as [(String, String?)])
    func dates(pubDate: String, expected: String?) throws {
        #expect(try item("<guid>post-1</guid><pubDate>\(pubDate)</pubDate>").publishedAt == expected.map(at))
    }

    @Test(arguments: [
        ("Friday 18 December 2026 10:00:00 +05:30", "2026-12-18T04:30:00Z"),
        ("18 DEC 2026 10:00 -0330", "2026-12-18T13:30:00Z"),
        ("Fri, 18 Dec 2026 10:00:00 XYZ", "2026-12-18T10:00:00Z"),
        ("Fri, 18 Dec 98 10:00:00 EST", "1998-12-18T15:00:00Z"),
        ("18 Dec 2026", "2026-12-18T00:00:00Z"),
        ("2026-12-18 10:00:00.000+0100", "2026-12-18T09:00:00Z"),
        ("18 Dec 2026 25:00 GMT", nil), ("18 Dec 2026 10:00 GMT or so", nil), ("18 Foo 2026", nil), ("2026-13-18", nil), ("20261218", nil),
    ] as [(String, String?)])
    func otherDatesOfFeeds(pubDate: String, expected: String?) throws {
        #expect(try item("<guid>post-1</guid><pubDate>\(pubDate)</pubDate>").publishedAt == expected.map(at))
    }

    @Test(arguments: [
        ("2026-12-18T10:00:00Z", "2026-12-18T10:00:00Z"), ("2026-12-18T10:00Z", "2026-12-18T10:00:00Z"), ("2026-12-18", "2026-12-18T00:00:00Z"),
    ])
    func theDublinCoreDateCountsWithoutAPubDate(date: String, expected: String) throws {
        let dcDate = "<dc:date>\(date)</dc:date>"
        #expect(try item("<guid>post-1</guid>" + dcDate).publishedAt == at(expected))
        #expect(try item("<guid>post-1</guid><pubDate>Thu, 17 Dec 2026 10:00:00 GMT</pubDate>" + dcDate).publishedAt == at("2026-12-17T10:00:00Z"))
    }
}
