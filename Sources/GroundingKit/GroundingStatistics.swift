/// Running totals across every answer one verifier has seen.
public struct GroundingStatistics: Sendable, Equatable {
    public private(set) var answersVerified = 0
    public private(set) var claimsChecked = 0
    public private(set) var citationIssues = 0
    public private(set) var levels: [SupportLevel: Int] = [:]
    public private(set) var decisions: [GroundingDecision.Kind: Int] = [:]

    public init() {}

    public func count(of level: SupportLevel) -> Int {
        levels[level] ?? 0
    }

    public func count(of kind: GroundingDecision.Kind) -> Int {
        decisions[kind] ?? 0
    }

    mutating func record(_ report: GroundingReport) {
        answersVerified += 1
        claimsChecked += report.claimCount()
        for verdict in report.verdicts {
            levels[verdict.level, default: 0] += 1
            citationIssues += verdict.citationIssues.count
        }
        decisions[report.decision.kind(), default: 0] += 1
    }
}
