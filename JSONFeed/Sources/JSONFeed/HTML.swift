/// Plain text as HTML: `<`, `>` and `&` are escaped, and a line break is `<br>`. An `&` that starts an entity stays, because feeds have
/// entities in plain text too.
func html(ofText text: String) -> String {
    // By scalars, because `<` with a combining mark after it is another character, but in HTML it is still a `<`.
    let special = /&(?!#[0-9]++;|#[xX][0-9a-fA-F]++;|[a-zA-Z][a-zA-Z0-9]*+;)|<|>|\r\n|\r|\n/.matchingSemantics(.unicodeScalar)
    return text.replacing(special) { match in
        switch match.output {
        case "&": "&amp;"
        case "<": "&lt;"
        case ">": "&gt;"
        default: "<br>"
        }
    }
}

/// The standard says that a summary is plain text, but some feeds have HTML there. An end tag such as `</p>` tells: such a summary stays
/// as it is.
func html(ofSummary text: String) -> String {
    text.contains(/<\/[a-zA-Z][a-zA-Z0-9]*+\s*+>/) ? text : html(ofText: text)
}
