/// How strongly one source backs one claim.
///
/// The scorer *measures* and never *judges*: it reports a score, the best matching passage, and
/// any conflict it noticed, and ``GroundingVerifier`` alone decides what those mean under a policy.
/// Keeping the threshold out of here is what lets the same scorer serve a strict legal gate and a
/// lenient chat gate without being reconfigured.
public protocol ClaimSupportScoring: Sendable {
    func assess(claim: String, against source: SourceDocument) -> SourceAssessment
}
