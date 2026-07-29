/// How well the evidence backs one claim.
///
/// `unsupported` and `contradicted` are deliberately separate. Silence in the sources is a
/// *retrieval* problem — the passage that would have backed the claim was never fetched.
/// A source that says the opposite is a *model* problem. Collapsing both into "ungrounded" sends
/// you to fix the wrong half of the pipeline.
///
/// `notEvaluable` exists because an answer contains sentences that assert nothing — "Here is what
/// I found." A layer that insisted every segment be a factual claim would fail on the segments
/// that are not, so those are named and then excluded from the grounding requirement.
public enum SupportLevel: String, Sendable, Equatable, CaseIterable {
    case supported
    case partiallySupported
    case unsupported
    case contradicted
    case notEvaluable

    /// Whether this level counts as evidence-backed for the purposes of source coverage.
    public func isBacked() -> Bool {
        self == .supported || self == .partiallySupported
    }

    /// Whether the level describes a segment that made a checkable assertion.
    public func isCheckable() -> Bool {
        self != .notEvaluable
    }
}
