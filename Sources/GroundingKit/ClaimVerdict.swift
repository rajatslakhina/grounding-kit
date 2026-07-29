/// One claim, its level, the evidence behind that level, and anything wrong with its attribution.
///
/// Grounding and attribution are reported side by side but computed differently: `level` comes
/// from the *whole* evidence set, `citationIssues` from the sources this claim actually cited. A
/// claim can therefore be `supported` and still carry a `citationDoesNotSupport` — grounded by a
/// passage, attributed to a different one.
public struct ClaimVerdict: Sendable, Equatable {
    public let claim: Claim
    public let level: SupportLevel
    public let support: SourceAssessment
    public let citationIssues: [CitationIssue]

    public init(
        claim: Claim,
        level: SupportLevel,
        support: SourceAssessment,
        citationIssues: [CitationIssue]
    ) {
        self.claim = claim
        self.level = level
        self.support = support
        self.citationIssues = citationIssues
    }

    /// The passage a reader would be shown as evidence, when there is one.
    public func evidence() -> TextSpan? {
        guard level.isBacked() || level == .contradicted else { return nil }
        return support.span
    }
}
