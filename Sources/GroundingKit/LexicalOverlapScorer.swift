/// The default scorer: what fraction of the claim's content terms appear in the single best
/// passage of the source.
///
/// The score is **recall over the claim**, not a symmetric similarity, because the question being
/// asked is "is all of this claim covered by that passage" — a long passage that happens to
/// contain the claim is a perfectly good source, and a Jaccard score would punish it for length.
public struct LexicalOverlapScorer: ClaimSupportScoring {
    public init() {}

    public func assess(claim: String, against source: SourceDocument) -> SourceAssessment {
        let claimTerms = TextNormalizer.contentTerms(in: claim)
        guard !claimTerms.isEmpty else {
            return SourceAssessment(sourceID: source.id, score: 0, span: nil, conflict: nil)
        }
        var best: TextSpan?
        var bestScore = 0.0
        for span in SentenceSplitter.sentences(in: source.text) {
            let score = overlap(of: claimTerms, with: span.text)
            if score > bestScore {
                bestScore = score
                best = span
            }
        }
        guard let span = best else {
            return SourceAssessment(sourceID: source.id, score: 0, span: nil, conflict: nil)
        }
        return SourceAssessment(
            sourceID: source.id,
            score: bestScore,
            span: span,
            conflict: conflict(between: claim, and: span.text)
        )
    }

    private func overlap(of claimTerms: Set<String>, with passage: String) -> Double {
        let passageTerms = TextNormalizer.contentTerms(in: passage)
        let shared = claimTerms.intersection(passageTerms).count
        return Double(shared) / Double(claimTerms.count)
    }

    /// Polarity is checked before quantity: a passage that asserts the opposite is refuting the
    /// claim outright, which is a more useful thing to report than a number that failed to match
    /// inside a sentence that was negated anyway.
    ///
    /// `min()` on both sides is only there to keep the reported pair stable across `Set` ordering.
    private func conflict(between claim: String, and passage: String) -> SupportConflict? {
        if TextNormalizer.isNegated(claim) != TextNormalizer.isNegated(passage) {
            return .polarity
        }
        let claimNumbers = TextNormalizer.numericTerms(in: claim)
        let passageNumbers = TextNormalizer.numericTerms(in: passage)
        guard let claimed = claimNumbers.subtracting(passageNumbers).min(),
              let stated = passageNumbers.min() else { return nil }
        return .quantity(claim: claimed, source: stated)
    }
}
