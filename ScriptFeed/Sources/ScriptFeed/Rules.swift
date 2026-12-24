import Foundation

/// The items in what a script printed: a JSON object on each line.
func feed(printed output: Data, from url: URL) throws(ScriptError) -> Feed {
    // Only a line feed ends a line. `isNewline` would also split at U+2028, which `jq` leaves in a text as it is.
    let lines = output.split(separator: 0x0A)
        .map { String(decoding: $0, as: UTF8.self) }  // Half a character becomes "�": the decoder would refuse it.
        .filter { !$0.allSatisfy(\.isWhitespace) }

    let decoder = JSONDecoder()
    let items = lines.compactMap { try? decoder.decode(Line.self, from: Data($0.utf8)) }.compactMap { line in
        (line.id ?? line.title).map { FeedItem(id: $0, title: line.title) }
    }
    guard lines.isEmpty || !items.isEmpty else { throw .wrongFormat }
    return Feed(website: url, items: items)
}

/// One line that a script printed.
struct Line: Decodable {
    var id: String?
    var title: String?
}
