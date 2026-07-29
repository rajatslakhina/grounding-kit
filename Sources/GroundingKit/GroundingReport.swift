/// Everything one verification found, at the granularity a caller can act on.
///
/// `unusedSources` is here for the same reason the verdicts are per claim: a retrieval set where
/// half the passages went untouched is a retrieval problem that never shows up in a grounding
/// score, because the claims that *were* made are all perfectly supported.
public struct GroundingReport: Sendable, Equatable {
    public let verdicts: [ClaimVerdict]
    public let violations: [GroundingViolation]
    public let decision: GroundingDecision
    public let usedSources: [SourceID]
    public let unusedSources: [SourceID]

    public init(
        verdicts: [ClaimVerdict],
        violations: [GroundingViolation],
        decision: GroundingDecision,
        usedSources: [SourceID],
        unusedSources: [SourceID]
    ) {
        self.verdicts = verdicts
        self.violations = violations
        self.decision = decision
        self.usedSources = usedSources
        self.unusedSources = unusedSources
    }

    public func verdicts(at level: SupportLevel) -> [ClaimVerdict] {
        verdicts.filter { $0.level == level }
    }

    public func count(of level: SupportLevel) -> Int {
        verdicts(at: level).count
    }

    public func claimCount() -> Int {
        verdicts.count
    }

    /// Supported claims over checkable claims. Segments that assert nothing are excluded from
    /// both sides, so a chatty preamble cannot drag the figure down or prop it up.
    public func groundedFraction() -> Double {
        let checkable = verdicts.filter { $0.level.isCheckable() }.count
        guard checkable > 0 else { return 0 }
        return Double(count(of: .supported)) / Double(checkable)
    }
}
