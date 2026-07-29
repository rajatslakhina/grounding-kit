/// One specific reason an answer failed its policy, always naming the claim it came from.
///
/// A single "answer not grounded" is useless to whoever has to act on it. Every violation here
/// carries a claim identifier, so the report says which sentence to delete, re-retrieve for, or
/// re-cite.
public enum GroundingViolation: Sendable, Equatable {
    case unsupportedClaim(claimID: String)
    case contradictedClaim(claimID: String, source: SourceID)
    case partialSupportNotAllowed(claimID: String)
    case citation(claimID: String, issue: CitationIssue)

    /// The claim this violation belongs to.
    public func claimID() -> String {
        switch self {
        case .unsupportedClaim(let claimID),
             .partialSupportNotAllowed(let claimID),
             .contradictedClaim(let claimID, _),
             .citation(let claimID, _):
            return claimID
        }
    }
}
