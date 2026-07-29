/// One entry in the audit trail.
///
/// Events carry a monotonic `sequence` and the caller's `tick`, never a wall-clock reading, so a
/// recorded trail is reproducible and can be asserted exactly.
public struct GroundingEvent: Sendable, Equatable, CustomStringConvertible {
    public enum Kind: Sendable, Equatable {
        case verificationStarted(claims: Int, sources: Int)
        case claimAssessed(claimID: String, level: SupportLevel, source: SourceID, score: Double)
        case citationFlagged(claimID: String, issue: CitationIssue)
        case decisionReached(GroundingDecision.Kind, violations: Int)
    }

    public let sequence: Int
    public let tick: Int
    public let kind: Kind

    public init(sequence: Int, tick: Int, kind: Kind) {
        self.sequence = sequence
        self.tick = tick
        self.kind = kind
    }

    public var description: String {
        "#\(sequence) t\(tick) \(kind)"
    }
}
