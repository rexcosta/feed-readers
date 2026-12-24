/// The text with one plain space for each run of spaces and line breaks, and none at its ends. Nil when nothing is left.
func oneLine(_ text: some StringProtocol) -> String? {
    let line = text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    return line.isEmpty ? nil : line
}

/// A title on one line, without HTML. It can be text or HTML and nothing in the feed says which, so only tags that people use in a
/// title count: `Array<Element>` stays, and so does `<div>`.
func plainText(_ title: String) -> String? {
    // The tags go first: the `<b>` that `&lt;b&gt;` stands for is text.
    let withoutTags = replacing(in: title, from: "<", to: ">", with: replacement(ofTag:))
    return oneLine(replacing(in: withoutTags, from: "&", to: ";", with: character(ofEntity:)))
}

/// Replaces what is between `open` and the next `close`, and these two, where `replacement` has something for it.
private func replacing(in text: String, from open: Character, to close: Character, with replacement: (Substring) -> String?) -> String {
    let parts = text.split(separator: open, omittingEmptySubsequences: false)
    return parts.dropFirst().reduce(into: String(parts[0])) { result, part in
        if let end = part.firstIndex(of: close), let new = replacement(part[..<end]) {
            result += new + part[end...].dropFirst()
        } else {
            result += String(open) + part
        }
    }
}

/// The tags that HTML has for text inside a line. In small letters only, because `<S>` is more likely code.
private let tagsInALine = Set("""
    a abbr acronym b bdi bdo big cite code del dfn em font i ins kbd mark q s samp small span strike strong sub sup tt u var wbr
    """.split(separator: " "))

/// Nothing for a tag inside a line, a space for one that breaks the line, and nil for what is no tag for text.
private func replacement(ofTag tag: Substring) -> String? {
    let name = tag.drop { $0 == "/" }.prefix { $0 != "/" && !$0.isWhitespace }
    if name == "br" || name == "p" { return " " }
    return tagsInALine.contains(name) ? "" : nil
}

/// The names of Latin-1 and of typography.
private let entities: [Substring: String] = {
    let latin1 = """
        nbsp iexcl cent pound curren yen brvbar sect uml copy ordf laquo not shy reg macr \
        deg plusmn sup2 sup3 acute micro para middot cedil sup1 ordm raquo frac14 frac12 frac34 iquest \
        Agrave Aacute Acirc Atilde Auml Aring AElig Ccedil Egrave Eacute Ecirc Euml Igrave Iacute Icirc Iuml \
        ETH Ntilde Ograve Oacute Ocirc Otilde Ouml times Oslash Ugrave Uacute Ucirc Uuml Yacute THORN szlig \
        agrave aacute acirc atilde auml aring aelig ccedil egrave eacute ecirc euml igrave iacute icirc iuml \
        eth ntilde ograve oacute ocirc otilde ouml divide oslash ugrave uacute ucirc uuml yacute thorn yuml
        """
    let others: [Substring: String] = [
        "amp": "&", "lt": "<", "gt": ">", "quot": "\"", "apos": "'", "ndash": "–", "mdash": "—", "lsquo": "‘", "rsquo": "’", "sbquo": "‚",
        "ldquo": "“", "rdquo": "”", "bdquo": "„", "lsaquo": "‹", "rsaquo": "›", "hellip": "…", "bull": "•", "trade": "™", "euro": "€",
    ]
    return zip(latin1.split(separator: " "), UInt8(0xA0)...0xFF).reduce(into: others) { $0[$1.0] = String(Unicode.Scalar($1.1)) }
}()

/// The character of `amp`, `#8217` or `#x2026`. Nil when there is none.
private func character(ofEntity name: Substring) -> String? {
    guard name.first == "#" else { return entities[name] }
    let number = name.dropFirst()
    let code = number.first?.lowercased() == "x" ? UInt32(number.dropFirst(), radix: 16) : UInt32(number)
    guard let code, code != 0, let scalar = Unicode.Scalar(code) else { return nil }
    return String(scalar)
}
