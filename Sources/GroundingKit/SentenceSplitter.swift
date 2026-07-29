import Foundation

/// Sentence boundaries, used both to segment an answer into claims and to find the passage inside
/// a source that best matches one.
///
/// A full stop only ends a sentence when what follows is whitespace or the end of the text, and
/// when the word it closes is not a known abbreviation. That covers the two failures that actually
/// matter for grounding: `2.5 GB` must not become two claims, and `e.g. the free tier` must not
/// either — both would split a single assertion in half and make it unverifiable.
enum SentenceSplitter {
    static let abbreviations: Set<String> = [
        "e.g", "i.e", "dr", "mr", "mrs", "ms", "vs", "etc", "approx", "fig", "al", "inc", "ltd",
        "no", "st", "jr", "sr"
    ]

    static func sentences(in text: String) -> [TextSpan] {
        let characters = Array(text)
        var spans: [TextSpan] = []
        var start = 0
        for index in characters.indices where characters[index].isNewline
            || isTerminator(at: index, in: characters) {
            append(&spans, characters: characters, from: start, to: index + 1)
            start = index + 1
        }
        append(&spans, characters: characters, from: start, to: characters.count)
        return spans
    }

    private static func append(
        _ spans: inout [TextSpan],
        characters: [Character],
        from start: Int,
        to end: Int
    ) {
        guard start < end else { return }
        let raw = String(characters[start..<end])
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let leading = raw.prefix { $0.isWhitespace }.count
        spans.append(TextSpan(offset: start + leading, length: trimmed.count, text: trimmed))
    }

    private static func isTerminator(at index: Int, in characters: [Character]) -> Bool {
        let character = characters[index]
        guard character == "." || character == "!" || character == "?" else { return false }
        let next = index + 1
        if next < characters.count, !characters[next].isWhitespace { return false }
        guard character == "." else { return true }
        return !endsWithAbbreviation(before: index, in: characters)
    }

    private static func endsWithAbbreviation(before index: Int, in characters: [Character]) -> Bool {
        var word = ""
        var cursor = index - 1
        while cursor >= 0, characters[cursor].isLetter || characters[cursor] == "." {
            word.insert(characters[cursor], at: word.startIndex)
            cursor -= 1
        }
        while word.hasSuffix(".") {
            word.removeLast()
        }
        return abbreviations.contains(word.lowercased())
    }
}
