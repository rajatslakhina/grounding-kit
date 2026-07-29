import XCTest
import GroundingKit

final class ValueTypeTests: XCTestCase {
    func testSourceIDTrimsOrdersAndDescribesItself() {
        XCTAssertEqual(SourceID(" doc-1 "), SourceID("doc-1"))
        XCTAssertEqual(SourceID("doc-1").description, "doc-1")
        XCTAssertTrue(SourceID("a") < SourceID("b"))
        XCTAssertFalse(SourceID("b") < SourceID("a"))
        XCTAssertTrue(SourceID("   ").isEmpty())
        XCTAssertFalse(SourceID("a").isEmpty())
    }

    func testEvidenceSetRefusesEmptyDuplicateAndUnnamedSources() {
        XCTAssertThrowsError(try EvidenceSet([])) {
            XCTAssertEqual($0 as? GroundingError, .emptyEvidence)
        }
        XCTAssertThrowsError(
            try EvidenceSet([SourceDocument(id: SourceID(" "), text: "x")])
        ) {
            XCTAssertEqual($0 as? GroundingError, .emptySourceID)
        }
        XCTAssertThrowsError(try EvidenceSet([Fixtures.plans, Fixtures.plans])) {
            XCTAssertEqual($0 as? GroundingError, .duplicateSource(SourceID("doc-plans")))
        }
    }

    func testEvidenceSetLooksDocumentsUp() throws {
        let evidence = try Fixtures.knowledgeBase()
        XCTAssertEqual(evidence.count(), 3)
        XCTAssertEqual(evidence.identifiers(), [
            SourceID("doc-plans"), SourceID("doc-backups"), SourceID("doc-support")
        ])
        XCTAssertEqual(evidence.document(SourceID("doc-plans")), Fixtures.plans)
        XCTAssertNil(evidence.document(SourceID("nope")))
        XCTAssertTrue(evidence.contains(SourceID("doc-support")))
        XCTAssertFalse(evidence.contains(SourceID("nope")))
    }

    func testTextSpanReportsItsEndAndDescribesItself() {
        let span = TextSpan(offset: 4, length: 3, text: "abc")
        XCTAssertEqual(span.endOffset(), 7)
        XCTAssertEqual(span.description, "4..<7 \"abc\"")
    }

    func testSupportLevelClassifiesItself() {
        XCTAssertTrue(SupportLevel.supported.isBacked())
        XCTAssertTrue(SupportLevel.partiallySupported.isBacked())
        XCTAssertFalse(SupportLevel.unsupported.isBacked())
        XCTAssertFalse(SupportLevel.contradicted.isBacked())
        XCTAssertTrue(SupportLevel.contradicted.isCheckable())
        XCTAssertFalse(SupportLevel.notEvaluable.isCheckable())
    }

    func testViolationsAlwaysNameTheirClaim() {
        let issue = CitationIssue.unknownSource(SourceID("doc-9"))
        XCTAssertEqual(GroundingViolation.unsupportedClaim(claimID: "c1").claimID(), "c1")
        XCTAssertEqual(GroundingViolation.partialSupportNotAllowed(claimID: "c2").claimID(), "c2")
        XCTAssertEqual(
            GroundingViolation.contradictedClaim(claimID: "c3", source: SourceID("d")).claimID(),
            "c3"
        )
        XCTAssertEqual(GroundingViolation.citation(claimID: "c4", issue: issue).claimID(), "c4")
    }

    func testDecisionsReportTheirKindAndPublishableText() {
        XCTAssertEqual(GroundingDecision.accepted.kind(), .accepted)
        XCTAssertNil(GroundingDecision.accepted.publishableAnswer())
        XCTAssertEqual(GroundingDecision.revised(answer: "a", removed: ["c1"]).kind(), .revised)
        XCTAssertEqual(
            GroundingDecision.revised(answer: "a", removed: []).publishableAnswer(),
            "a"
        )
        XCTAssertEqual(GroundingDecision.annotated(answer: "b").kind(), .annotated)
        XCTAssertEqual(GroundingDecision.annotated(answer: "b").publishableAnswer(), "b")
        XCTAssertEqual(GroundingDecision.refused(violations: []).kind(), .refused)
        XCTAssertNil(GroundingDecision.refused(violations: []).publishableAnswer())
    }

    func testEventDescribesItself() {
        let event = GroundingEvent(
            sequence: 2,
            tick: 7,
            kind: .verificationStarted(claims: 1, sources: 3)
        )
        XCTAssertEqual(event.description, "#2 t7 verificationStarted(claims: 1, sources: 3)")
    }

    func testEmptyStatisticsCountZero() {
        let stats = GroundingStatistics()
        XCTAssertEqual(stats.count(of: SupportLevel.supported), 0)
        XCTAssertEqual(stats.count(of: GroundingDecision.Kind.refused), 0)
        XCTAssertEqual(stats.answersVerified, 0)
        XCTAssertTrue(stats.levels.isEmpty)
        XCTAssertTrue(stats.decisions.isEmpty)
    }

    func testClaimVerdictShowsEvidenceOnlyWhenThereIsSome() {
        let claim = Claim(
            id: "c1",
            text: "t",
            rawText: "t",
            citations: [],
            span: TextSpan(offset: 0, length: 1, text: "t")
        )
        let span = TextSpan(offset: 0, length: 1, text: "s")
        let assessment = SourceAssessment(
            sourceID: SourceID("d"),
            score: 1,
            span: span,
            conflict: nil
        )
        let backed = ClaimVerdict(
            claim: claim, level: .supported, support: assessment, citationIssues: []
        )
        let refuted = ClaimVerdict(
            claim: claim, level: .contradicted, support: assessment, citationIssues: []
        )
        let missing = ClaimVerdict(
            claim: claim, level: .unsupported, support: assessment, citationIssues: []
        )
        XCTAssertEqual(backed.evidence(), span)
        XCTAssertEqual(refuted.evidence(), span)
        XCTAssertNil(missing.evidence())
    }
}
