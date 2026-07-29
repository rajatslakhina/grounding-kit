/// What one source had to say about one claim.
///
/// `span` is the passage that scored highest — the evidence a reader would be shown. A
/// `supported` verdict without a span is not produced by this package: support is evidenced by a
/// quotable range, never by a number on its own.
public struct SourceAssessment: Sendable, Equatable {
    public let sourceID: SourceID
    public let score: Double
    public let span: TextSpan?
    public let conflict: SupportConflict?

    public init(sourceID: SourceID, score: Double, span: TextSpan?, conflict: SupportConflict?) {
        self.sourceID = sourceID
        self.score = score
        self.span = span
        self.conflict = conflict
    }
}
