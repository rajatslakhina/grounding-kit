import XCTest
@testable import GroundingKit

final class TextNormalizerTests: XCTestCase {
    func testContractedNegationsExpandToTheSameAssertion() {
        XCTAssertTrue(TextNormalizer.isNegated("the tier doesn't include backups"))
        XCTAssertTrue(TextNormalizer.isNegated("we can't ship it"))
        XCTAssertTrue(TextNormalizer.isNegated("it won\u{2019}t ship"))
        XCTAssertFalse(TextNormalizer.isNegated("the tier includes backups"))
    }

    func testTwoNegationsRestoreThePositive() {
        XCTAssertFalse(TextNormalizer.isNegated("not without backups"))
    }

    func testDecimalPointsSurviveAndFullStopsDoNot() {
        XCTAssertEqual(TextNormalizer.tokens(in: "2.5 GB."), ["2.5", "gb"])
        XCTAssertEqual(TextNormalizer.tokens(in: ".5 is small"), ["5", "is", "small"])
        XCTAssertEqual(TextNormalizer.tokens(in: "storage."), ["storage"])
        XCTAssertEqual(TextNormalizer.tokens(in: "2.a"), ["2", "a"])
        XCTAssertEqual(TextNormalizer.tokens(in: "storage 2."), ["storage", "2"])
        XCTAssertEqual(TextNormalizer.tokens(in: "  spaced  "), ["spaced"])
        XCTAssertEqual(TextNormalizer.tokens(in: ""), [])
    }

    func testStopWordsAndNegationsLeaveTheContentTerms() {
        XCTAssertEqual(
            TextNormalizer.contentTerms(in: "The tier does not include backups"),
            ["tier", "include", "backups"]
        )
    }

    func testNumbersAreCanonicalised() {
        XCTAssertEqual(TextNormalizer.numericTerms(in: "10.0 and 2.50"), ["10", "2.5"])
        XCTAssertEqual(TextNormalizer.numericTerms(in: "007 units"), ["7"])
        XCTAssertEqual(TextNormalizer.numericTerms(in: "0.5 of it"), ["0.5"])
        XCTAssertEqual(TextNormalizer.numericTerms(in: "0 left"), ["0"])
        XCTAssertTrue(TextNormalizer.numericTerms(in: "no numbers here").isEmpty)
    }
}

final class SentenceSplitterTests: XCTestCase {
    func testSplitsOnTerminatorsAndNewlines() {
        let spans = SentenceSplitter.sentences(in: "One. Two! Three?\nFour")
        XCTAssertEqual(spans.map(\.text), ["One.", "Two!", "Three?", "Four"])
    }

    func testOffsetsPointAtTheTrimmedText() {
        let spans = SentenceSplitter.sentences(in: "  Hello there. Bye.")
        XCTAssertEqual(spans[0].offset, 2)
        XCTAssertEqual(spans[0].length, 12)
        XCTAssertEqual(spans[1].offset, 15)
    }

    func testAbbreviationsAndDecimalsDoNotEndASentence() {
        XCTAssertEqual(
            SentenceSplitter.sentences(in: "Use 2.5 GB, e.g. the Free tier.").map(\.text),
            ["Use 2.5 GB, e.g. the Free tier."]
        )
    }

    /// An ellipsis ends a sentence: the trailing dots are trimmed off the preceding word before it
    /// is weighed against the abbreviation list, so `Wait..` is judged as `Wait`.
    func testAnEllipsisEndsASentence() {
        XCTAssertEqual(
            SentenceSplitter.sentences(in: "Wait... ok.").map(\.text),
            ["Wait...", "ok."]
        )
    }

    func testBlankAndEmptyInputProduceNoSpans() {
        XCTAssertTrue(SentenceSplitter.sentences(in: "").isEmpty)
        XCTAssertTrue(SentenceSplitter.sentences(in: "  \n  ").isEmpty)
    }
}

final class SentenceClaimSegmenterTests: XCTestCase {
    private let segmenter = SentenceClaimSegmenter()

    func testMarkersBecomeCitationsAndLeaveTheProseAlone() {
        let claims = segmenter.claims(in: "The tier is 2 GB [doc-1].")
        XCTAssertEqual(claims.count, 1)
        XCTAssertEqual(claims[0].id, "c1")
        XCTAssertEqual(claims[0].text, "The tier is 2 GB.")
        XCTAssertEqual(claims[0].rawText, "The tier is 2 GB [doc-1].")
        XCTAssertEqual(claims[0].citations, [SourceID("doc-1")])
    }

    func testOneMarkerMayNameSeveralSourcesWithoutRepeatingThem() {
        let claims = segmenter.claims(in: "Both agree [doc-1, doc-2] and so does one [doc-1].")
        XCTAssertEqual(claims[0].citations, [SourceID("doc-1"), SourceID("doc-2")])
    }

    func testMarkdownLinksAreNotCitations() {
        let claims = segmenter.claims(in: "See [the docs](https://example.com) for more.")
        XCTAssertTrue(claims[0].citations.isEmpty)
        XCTAssertEqual(claims[0].text, "See [the docs](https://example.com) for more.")
    }

    func testBracketsThatAreNotMarkersAreLeftInPlace() {
        for answer in ["An unclosed [doc-1 marker.", "A spaced [see note] marker.",
                       "An empty [] marker."] {
            let claims = segmenter.claims(in: answer)
            XCTAssertTrue(claims[0].citations.isEmpty, answer)
            XCTAssertEqual(claims[0].text, answer, answer)
        }
    }

    /// An unclosed `[a` cannot be a marker, but the `[b]` inside it is a perfectly well-formed one
    /// and is read as such — the scan resumes rather than giving up on the rest of the sentence.
    func testAWellFormedMarkerInsideAnUnclosedOneIsStillRead() {
        let claims = segmenter.claims(in: "A nested [a[b] marker.")
        XCTAssertEqual(claims[0].citations, [SourceID("b")])
        XCTAssertEqual(claims[0].text, "A nested [a marker.")
    }

    func testASegmentWithoutWordsIsStillASegment() {
        let claims = segmenter.claims(in: "Fact [doc-1].\n---\nMore.")
        XCTAssertEqual(claims.map(\.text), ["Fact.", "---", "More."])
    }
}
