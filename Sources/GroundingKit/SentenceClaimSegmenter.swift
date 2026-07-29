import Foundation

/// The default segmenter: one claim per sentence, with `[doc-1]` markers pulled out of the text
/// and attached to the claim they close.
///
/// A marker is `[` … `]` containing comma-separated identifiers made only of letters, digits and
/// `-` `_` `.` `#` `:` `/`. A `]` immediately followed by `(` is a Markdown link label, not a
/// citation, and is left alone — otherwise every hyperlink in an answer would be reported as a
/// hallucinated source.
public struct SentenceClaimSegmenter: ClaimSegmenting {
    private static let identifierCharacters = Set("abcdefghijklmnopqrstuvwxyz"
        + "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-_.#:/")

    public init() {}

    public func claims(in answer: String) -> [Claim] {
        SentenceSplitter.sentences(in: answer).enumerated().map { index, span in
            let parsed = Self.stripCitations(from: span.text)
            return Claim(
                id: "c\(index + 1)",
                text: parsed.text,
                rawText: span.text,
                citations: parsed.citations,
                span: span
            )
        }
    }

    static func stripCitations(from text: String) -> (text: String, citations: [SourceID]) {
        let characters = Array(text)
        var remaining = ""
        var citations: [SourceID] = []
        var index = 0
        while index < characters.count {
            guard characters[index] == "[",
                  let close = closingBracket(after: index, in: characters),
                  !isMarkdownLink(closingAt: close, in: characters),
                  let parsed = identifiers(in: String(characters[(index + 1)..<close])) else {
                remaining.append(characters[index])
                index += 1
                continue
            }
            for identifier in parsed where !citations.contains(identifier) {
                citations.append(identifier)
            }
            index = close + 1
        }
        return (tidied(remaining), citations)
    }

    private static func closingBracket(after index: Int, in characters: [Character]) -> Int? {
        var cursor = index + 1
        while cursor < characters.count, characters[cursor] != "]", characters[cursor] != "[" {
            cursor += 1
        }
        guard cursor < characters.count, characters[cursor] == "]" else { return nil }
        return cursor
    }

    private static func isMarkdownLink(closingAt close: Int, in characters: [Character]) -> Bool {
        let next = close + 1
        return next < characters.count && characters[next] == "("
    }

    private static func identifiers(in body: String) -> [SourceID]? {
        let parts = body.split(separator: ",", omittingEmptySubsequences: false)
        var result: [SourceID] = []
        for part in parts {
            let identifier = SourceID(String(part))
            guard !identifier.isEmpty(),
                  identifier.rawValue.allSatisfy(identifierCharacters.contains) else { return nil }
            result.append(identifier)
        }
        return result
    }

    /// Collapses the whitespace a removed marker left behind, and closes the gap it opened before
    /// a closing punctuation mark, so the claim text reads the way the model wrote it.
    private static func tidied(_ text: String) -> String {
        var value = text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        for mark in [".", ",", ";", ":", "!", "?"] {
            value = value.replacingOccurrences(of: " " + mark, with: mark)
        }
        return value
    }
}
