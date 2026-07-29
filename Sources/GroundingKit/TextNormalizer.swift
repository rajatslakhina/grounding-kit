/// Turning text into the terms that get compared.
///
/// Everything here is deterministic and offline. No embedding model, no clock, no locale
/// database — the same claim against the same passage produces the same number on every machine,
/// which is the property that lets the whole package be asserted exactly in tests.
enum TextNormalizer {
    /// Words carried by almost every sentence, which would otherwise inflate every overlap score.
    static let stopWords: Set<String> = [
        "a", "an", "and", "are", "as", "at", "be", "been", "but", "by", "can", "did", "do", "does",
        "for", "from", "had", "has", "have", "if", "in", "into", "is", "it", "its", "may", "of",
        "on", "or", "that", "the", "their", "them", "then", "there", "these", "they", "this",
        "those", "to", "was", "were", "which", "will", "with", "you", "your"
    ]

    /// Words that flip an assertion. Kept out of the content terms so that "the tier includes
    /// backups" and "the tier does not include backups" score as the *same* subject — which is
    /// exactly what makes the polarity conflict detectable rather than invisible.
    static let negationTerms: Set<String> = [
        "not", "no", "never", "none", "cannot", "without", "neither", "nor"
    ]

    /// Lowercases, straightens typographic apostrophes, and expands contracted negations so that
    /// "doesn't" and "does not" are the same assertion.
    static func normalized(_ text: String) -> String {
        var value = text.lowercased()
        value = value.replacingOccurrences(of: "\u{2019}", with: "'")
        value = value.replacingOccurrences(of: "can't", with: "can not")
        value = value.replacingOccurrences(of: "won't", with: "will not")
        value = value.replacingOccurrences(of: "n't", with: " not")
        return value
    }

    /// Splits into alphanumeric tokens, keeping a decimal point only when it sits between two
    /// digits — so `2.5` survives as one number while the full stop ending a sentence does not.
    static func tokens(in text: String) -> [String] {
        let characters = Array(normalized(text))
        var result: [String] = []
        var current = ""
        for index in characters.indices {
            let character = characters[index]
            if character.isLetter || character.isNumber {
                current.append(character)
            } else if character == ".", isDecimalPoint(at: index, in: characters) {
                current.append(character)
            } else if !current.isEmpty {
                result.append(current)
                current = ""
            }
        }
        if !current.isEmpty {
            result.append(current)
        }
        return result
    }

    static func contentTerms(in text: String) -> Set<String> {
        Set(tokens(in: text).filter { !stopWords.contains($0) && !negationTerms.contains($0) })
    }

    /// Numbers written in the text, canonicalised so that `10`, `10.0` and `010` are one value.
    static func numericTerms(in text: String) -> Set<String> {
        Set(tokens(in: text).filter(isNumeric).map(canonicalNumber))
    }

    /// An odd count of negation words flips the assertion; an even count restores it.
    static func isNegated(_ text: String) -> Bool {
        tokens(in: text).filter(negationTerms.contains).count % 2 == 1
    }

    private static func isDecimalPoint(at index: Int, in characters: [Character]) -> Bool {
        guard index > 0, characters[index - 1].isNumber else { return false }
        let next = index + 1
        guard next < characters.count else { return false }
        return characters[next].isNumber
    }

    private static func isNumeric(_ token: String) -> Bool {
        token.allSatisfy { $0.isNumber || $0 == "." }
    }

    private static func canonicalNumber(_ token: String) -> String {
        var value = token
        if value.contains(".") {
            while value.hasSuffix("0") {
                value.removeLast()
            }
            if value.hasSuffix(".") {
                value.removeLast()
            }
        }
        while value.count > 1, value.hasPrefix("0"), !value.hasPrefix("0.") {
            value.removeFirst()
        }
        return value
    }
}

import Foundation
