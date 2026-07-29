/// One checkable segment of an answer.
///
/// `text` has the citation markers removed, because `[doc-1]` is not part of what the sentence
/// asserts and leaving it in would put `doc` and `1` into the terms being matched. `rawText` keeps
/// the segment as the model wrote it, which is what a stripped or annotated answer is rebuilt from.
public struct Claim: Sendable, Equatable, Identifiable {
    public let id: String
    public let text: String
    public let rawText: String
    public let citations: [SourceID]
    public let span: TextSpan

    public init(id: String, text: String, rawText: String, citations: [SourceID], span: TextSpan) {
        self.id = id
        self.text = text
        self.rawText = rawText
        self.citations = citations
        self.span = span
    }
}
