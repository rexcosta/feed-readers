import Foundation

/// Reads the XML of a feed into elements.
final class FeedXML: NSObject, XMLParserDelegate {
    private static let atom = "http://www.w3.org/2005/Atom"
    /// Blank space and the byte order mark of UTF-8. `XMLParser` fails when there is blank space before the declaration.
    private static let skippedBytes: Set<UInt8> = [0x09, 0x0A, 0x0D, 0x20, 0xEF, 0xBB, 0xBF]
    /// Deeper elements leave only their text. `XMLParser` has no limit, and thousands of elements in each other would
    /// be too much for the stack in `write(to:)`, which calls itself for each of them.
    private static let maxDepth = 100

    /// The root, or nil when the data has none or another one than the `feed` of Atom.
    private(set) var feed: Element?
    /// The line of the error in the XML, counted from the start of the data.
    private(set) var errorLine: Int?

    private let rootOnly: Bool
    /// The elements that have not ended, from the root on.
    private var open: [Element] = []
    /// The number of elements that have not ended and are too deep for `open`.
    private var tooDeep = 0

    init(_ data: Data, rootOnly: Bool = false) {
        self.rootOnly = rootOnly
        super.init()
        let start = data.firstIndex { !Self.skippedBytes.contains($0) } ?? data.endIndex
        let parser = XMLParser(data: data[start...])
        parser.shouldProcessNamespaces = true
        parser.shouldResolveExternalEntities = false
        parser.externalEntityResolvingPolicy = .never
        parser.delegate = self
        parser.parse()
        errorLine? += data[..<start].count { $0 == 0x0A }
    }

    func parser(
        _ parser: XMLParser, didStartElement name: String, namespaceURI: String?, qualifiedName: String?, attributes: [String: String]
    ) {
        let element = Element(name: name, isAtom: namespaceURI == Self.atom, attributes: attributes)
        if open.isEmpty {
            guard element.isAtom, name == "feed" else { return parser.abortParsing() }
            feed = element
            if rootOnly { return parser.abortParsing() }
        }
        if open.count < Self.maxDepth { open.append(element) } else { tooDeep += 1 }
    }

    func parser(_ parser: XMLParser, foundCharacters text: String) {
        // A long text comes in many pieces. Adding each one to the last would copy the text every time.
        if !open.isEmpty { open[open.count - 1].children.append(.text(text)) }
    }

    func parser(_ parser: XMLParser, didEndElement name: String, namespaceURI: String?, qualifiedName: String?) {
        guard tooDeep == 0 else { return tooDeep -= 1 }
        guard let element = open.popLast() else { return }
        if open.isEmpty { feed = element } else { open[open.count - 1].children.append(.element(element)) }
    }

    /// Only here is `lineNumber` the line of the error. After `parse()` it can be a later one.
    func parser(_ parser: XMLParser, parseErrorOccurred error: any Error) {
        errorLine = parser.lineNumber
    }
}
