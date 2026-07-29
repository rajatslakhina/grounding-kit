/// Why a passage that clearly talks about the same thing nonetheless refutes the claim.
///
/// A conflict is only meaningful once the claim and the passage already overlap strongly — two
/// sentences about different subjects cannot contradict each other, they are simply unrelated.
/// The scorer therefore always reports what it finds and lets ``GroundingVerifier`` decide when the
/// overlap was high enough for the conflict to mean anything.
public enum SupportConflict: Sendable, Equatable {
    /// The claim negates what the passage asserts, or the other way round.
    case polarity

    /// The claim states a quantity the passage does not carry, while the passage states one of
    /// its own — "10 GB" against "2 GB".
    case quantity(claim: String, source: String)
}
