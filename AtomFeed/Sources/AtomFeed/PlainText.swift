import Foundation

/// The text of some HTML, on one line. Nil when there is none.
func plainText(ofHTML html: String) -> String? {
    // `*+` never tries again with less, so that a long text with a `<` but no tag takes no longer than any other.
    let tag = /<(?:\/?([a-zA-Z][a-zA-Z0-9]*+)|[!?])(?:[^<>"']|"[^"]*"|'[^']*')*+>/.matchingSemantics(.unicodeScalar)
    let entity = /&(#?[a-zA-Z0-9]++);/.matchingSemantics(.unicodeScalar)
    return html
        .replacing(tag) { tagsBetweenWords.contains($0.1?.lowercased() ?? "") ? " " : "" }
        .replacing(entity) { character(of: $0.1).map(String.init) ?? String($0.0) }
        .onOneLine
}

extension String {
    /// Without the blank space at its ends. Nil when nothing is left.
    var trimmed: String? {
        let text = trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? nil : text
    }

    /// With one space between two words, and no other blank space. Nil when there are no words.
    var onOneLine: String? {
        let words = split(whereSeparator: \.isWhitespace)
        return words.isEmpty ? nil : words.joined(separator: " ")
    }
}

/// The tags that start a new line or a new cell in a browser.
private let tagsBetweenWords: Set = [
    "address", "article", "aside", "blockquote", "br", "dd", "div", "dl", "dt", "figcaption", "figure", "footer",
    "h1", "h2", "h3", "h4", "h5", "h6", "header", "hr", "li", "main", "nav", "ol", "p", "pre", "section", "table", "td", "th", "tr", "ul",
]

/// The character of an entity, such as `amp`, `#8217` or `#x2026`.
private func character(of entity: Substring) -> Character? {
    guard entity.first == "#" else { return namedCharacters[String(entity)] }
    let digits = entity.dropFirst()
    let code = digits.first?.lowercased() == "x" ? UInt32(digits.dropFirst(), radix: 16) : UInt32(digits)
    guard let code, code != 0, let scalar = Unicode.Scalar(code) else { return nil }
    return Character(scalar)
}

private let namedCharacters: [String: Character] = {
    // The names of U+00A0 to U+00FF, in this order.
    let latin1 = """
        nbsp iexcl cent pound curren yen brvbar sect uml copy ordf laquo not shy reg macr
        deg plusmn sup2 sup3 acute micro para middot cedil sup1 ordm raquo frac14 frac12 frac34 iquest
        Agrave Aacute Acirc Atilde Auml Aring AElig Ccedil Egrave Eacute Ecirc Euml Igrave Iacute Icirc Iuml
        ETH Ntilde Ograve Oacute Ocirc Otilde Ouml times Oslash Ugrave Uacute Ucirc Uuml Yacute THORN szlig
        agrave aacute acirc atilde auml aring aelig ccedil egrave eacute ecirc euml igrave iacute icirc iuml
        eth ntilde ograve oacute ocirc otilde ouml divide oslash ugrave uacute ucirc uuml yacute thorn yuml
        """.split(whereSeparator: \.isWhitespace)
    var characters: [String: Character] = [
        "amp": "&", "lt": "<", "gt": ">", "quot": "\"", "apos": "'",
        "ndash": "–", "mdash": "—", "lsquo": "‘", "rsquo": "’", "sbquo": "‚", "ldquo": "“", "rdquo": "”", "bdquo": "„",
        "lsaquo": "‹", "rsaquo": "›", "hellip": "…", "bull": "•", "trade": "™", "euro": "€",
    ]
    for (code, name) in zip(UInt8(0xA0)...UInt8.max, latin1) { characters[String(name)] = Character(Unicode.Scalar(code)) }
    return characters
}()
