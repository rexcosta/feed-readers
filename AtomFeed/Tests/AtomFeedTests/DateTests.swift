import AtomFeed
import Foundation
import Testing

@Suite struct DateTests {
    @Test(arguments: [
        ("2026-12-18T10:00:00Z", at("2026-12-18T10:00:00Z")), ("2026-12-18T10:00:00+01:00", at("2026-12-18T09:00:00Z")),
        ("2026-12-18T10:00:00-0800", at("2026-12-18T18:00:00Z")), ("2026-12-18T10:00:00.250Z", at("2026-12-18T10:00:00Z") + 0.25),
        ("2026-12-18T10:00Z", at("2026-12-18T10:00:00Z")), ("2026-12-18T10:00:00", at("2026-12-18T10:00:00Z")),
        ("2026-12-18", at("2026-12-18T00:00:00Z")), ("\n  2026-12-18t10:00:00z\n", at("2026-12-18T10:00:00Z")),
        ("2026-12-18 10:00:00", at("2026-12-18T10:00:00Z")), ("2028-02-29T23:59:59-05:30", at("2028-03-01T05:29:59Z")),
        ("2026-02-31T10:00:00Z", nil), ("2026-12-18T25:00:00Z", nil), ("soon", nil), ("", nil), ("  ", nil),
    ] as [(String, Date?)])
    func dates(inFeed: String, date: Date?) throws {
        #expect(try item("<updated>\(inFeed)</updated>") == FeedItem(id: "1", updatedAt: date))
        #expect(try item("<published>\(inFeed)</published>") == FeedItem(id: "1", publishedAt: date))
    }

    @Test func anEntryWithOnlyUpdatedWasNotPublished() throws {
        let item = try item("<updated>2026-12-18T10:00:00Z</updated>")
        #expect(item.updatedAt == at("2026-12-18T10:00:00Z"))
        #expect(item.publishedAt == nil)
    }
}
