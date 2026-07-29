import Foundation

/// Checks an answer against the passages it was given, one claim at a time, and applies a policy
/// to what it finds.
///
/// Grounding is measured against the **whole** evidence set; attribution is measured against the
/// sources each claim actually cited. Keeping the two apart is what lets the report say "this
/// sentence is true and cites the wrong document", which is a different repair from "this sentence
/// is not in the sources at all".
public actor GroundingVerifier {
    private let segmenter: any ClaimSegmenting
    private let scorer: any ClaimSupportScoring
    private var stats = GroundingStatistics()
    private var trail: [GroundingEvent] = []
    private var sequence = 0

    public init(
        segmenter: any ClaimSegmenting = SentenceClaimSegmenter(),
        scorer: any ClaimSupportScoring = LexicalOverlapScorer()
    ) {
        self.segmenter = segmenter
        self.scorer = scorer
    }

    public func verify(
        answer: String,
        against evidence: EvidenceSet,
        policy: GroundingPolicy = .strict,
        at tick: Int
    ) throws -> GroundingReport {
        guard !answer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw GroundingError.emptyAnswer
        }
        let claims = segmenter.claims(in: answer)
        record(.verificationStarted(claims: claims.count, sources: evidence.count()), at: tick)

        let verdicts = claims.map { verdict(for: $0, in: evidence, under: policy, at: tick) }
        let violations = Self.violations(in: verdicts, under: policy)
        let decision = Self.decision(for: verdicts, violations: violations, under: policy)
        record(.decisionReached(decision.kind(), violations: violations.count), at: tick)

        let used = Self.usedSources(in: verdicts)
        let report = GroundingReport(
            verdicts: verdicts,
            violations: violations,
            decision: decision,
            usedSources: used,
            unusedSources: evidence.identifiers().filter { !used.contains($0) }
        )
        stats.record(report)
        return report
    }

    public func statistics() -> GroundingStatistics {
        stats
    }

    public func events() -> [GroundingEvent] {
        trail
    }

    // MARK: - Per claim

    private func verdict(
        for claim: Claim,
        in evidence: EvidenceSet,
        under policy: GroundingPolicy,
        at tick: Int
    ) -> ClaimVerdict {
        // `documents` is never empty — `EvidenceSet` refuses that at construction — so the best
        // assessment is a value, not an optional, and no branch has to pretend otherwise.
        var assessments = [scorer.assess(claim: claim.text, against: evidence.documents[0])]
        var best = assessments[0]
        for document in evidence.documents.dropFirst() {
            let assessment = scorer.assess(claim: claim.text, against: document)
            assessments.append(assessment)
            if assessment.score > best.score {
                best = assessment
            }
        }
        let level = Self.level(for: claim, best: best, under: policy)
        let issues = citationIssues(
            for: claim,
            level: level,
            in: evidence,
            from: assessments,
            under: policy
        )
        record(
            .claimAssessed(
                claimID: claim.id,
                level: level,
                source: best.sourceID,
                score: best.score
            ),
            at: tick
        )
        for issue in issues {
            record(.citationFlagged(claimID: claim.id, issue: issue), at: tick)
        }
        return ClaimVerdict(claim: claim, level: level, support: best, citationIssues: issues)
    }

    /// A segment with no content terms asserts nothing checkable — "Here is what I found." Naming
    /// that outcome is honest about what the code actually determined; calling it "unsupported"
    /// would report a connective sentence as a hallucination.
    private static func level(
        for claim: Claim,
        best: SourceAssessment,
        under policy: GroundingPolicy
    ) -> SupportLevel {
        guard !TextNormalizer.contentTerms(in: claim.text).isEmpty else { return .notEvaluable }
        guard best.span != nil, best.score >= policy.partialThreshold else { return .unsupported }
        guard best.score >= policy.supportThreshold else { return .partiallySupported }
        return best.conflict == nil ? .supported : .contradicted
    }

    private func citationIssues(
        for claim: Claim,
        level: SupportLevel,
        in evidence: EvidenceSet,
        from assessments: [SourceAssessment],
        under policy: GroundingPolicy
    ) -> [CitationIssue] {
        guard level.isCheckable() else { return [] }
        guard !claim.citations.isEmpty else {
            return policy.requiresCitations ? [.missingCitation] : []
        }
        return claim.citations.compactMap { cited in
            guard evidence.contains(cited) else { return .unknownSource(cited) }
            let assessment = assessments.first { $0.sourceID == cited }
            guard let score = assessment?.score, score >= policy.acceptedScore() else {
                return .citationDoesNotSupport(cited)
            }
            return nil
        }
    }

    // MARK: - Policy

    /// The unsupported allowance is a budget for the whole answer, not a per-claim pardon: once it
    /// is blown, every unsupported claim is named, because "one of these four is over budget" is
    /// not something a caller can act on.
    private static func violations(
        in verdicts: [ClaimVerdict],
        under policy: GroundingPolicy
    ) -> [GroundingViolation] {
        var result: [GroundingViolation] = []
        let unsupported = verdicts.filter { $0.level == .unsupported }.count
        for verdict in verdicts {
            switch verdict.level {
            case .contradicted:
                result.append(.contradictedClaim(
                    claimID: verdict.claim.id,
                    source: verdict.support.sourceID
                ))
            case .unsupported where unsupported > policy.maxUnsupportedClaims:
                result.append(.unsupportedClaim(claimID: verdict.claim.id))
            case .partiallySupported where !policy.allowsPartialSupport:
                result.append(.partialSupportNotAllowed(claimID: verdict.claim.id))
            default:
                break
            }
            result.append(contentsOf: verdict.citationIssues.map {
                .citation(claimID: verdict.claim.id, issue: $0)
            })
        }
        return result
    }

    /// Stripping removes a claim for *any* violation attached to it, including a citation-only
    /// one: a claim you cannot attribute is a claim you cannot publish. If that leaves nothing,
    /// the answer is refused rather than returned empty — an empty revision reads as success.
    private static func decision(
        for verdicts: [ClaimVerdict],
        violations: [GroundingViolation],
        under policy: GroundingPolicy
    ) -> GroundingDecision {
        guard !violations.isEmpty else { return .accepted }
        let offending = Set(violations.map { $0.claimID() })
        switch policy.disposition {
        case .refuse:
            return .refused(violations: violations)
        case .strip:
            let kept = verdicts.filter { !offending.contains($0.claim.id) }
            guard !kept.isEmpty else { return .refused(violations: violations) }
            return .revised(
                answer: kept.map(\.claim.rawText).joined(separator: " "),
                removed: verdicts.map(\.claim.id).filter(offending.contains)
            )
        case .annotate:
            let annotated = verdicts.map { verdict -> String in
                guard offending.contains(verdict.claim.id) else { return verdict.claim.rawText }
                return "\(verdict.claim.rawText) [\(verdict.level.rawValue)]"
            }
            return .annotated(answer: annotated.joined(separator: " "))
        }
    }

    private static func usedSources(in verdicts: [ClaimVerdict]) -> [SourceID] {
        var used: [SourceID] = []
        for verdict in verdicts where verdict.level.isBacked() {
            let source = verdict.support.sourceID
            if !used.contains(source) {
                used.append(source)
            }
        }
        return used
    }

    private func record(_ kind: GroundingEvent.Kind, at tick: Int) {
        sequence += 1
        trail.append(GroundingEvent(sequence: sequence, tick: tick, kind: kind))
    }
}
