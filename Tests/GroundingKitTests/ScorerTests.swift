import XCTest
import GroundingKit

final class LexicalOverlapScorerTests: XCTestCase {
    private let scorer = LexicalOverlapScorer()

    func testFullCoverageOfTheClaimScoresOneAndQuotesTheSentence() {
        let assessment = scorer.assess(
            claim: "The Free tier includes 2 GB of storage.",
            against: Fixtures.plans
        )
        XCTAssertEqual(assessment.sourceID, SourceID("doc-plans"))
        XCTAssertEqual(assessment.score, 1.0, accuracy: 0.0001)
        XCTAssertEqual(
            assessment.span?.text,
            "The Free tier includes 2 GB of storage and one project."
        )
        XCTAssertNil(assessment.conflict)
    }

    func testPartialCoverageScoresTheFractionOfTheClaimThatIsCovered() {
        let assessment = scorer.assess(
            claim: "alpha beta delta epsilon",
            against: SourceDocument(id: SourceID("d"), text: "alpha beta gamma.")
        )
        XCTAssertEqual(assessment.score, 0.5, accuracy: 0.0001)
    }

    func testAClaimWithNoContentTermsScoresZeroWithNoSpan() {
        let assessment = scorer.assess(claim: "---", against: Fixtures.plans)
        XCTAssertEqual(assessment.score, 0)
        XCTAssertNil(assessment.span)
    }

    func testASourceWithNoSentencesScoresZeroWithNoSpan() {
        let assessment = scorer.assess(
            claim: "the tier includes storage",
            against: SourceDocument(id: SourceID("empty"), text: "   ")
        )
        XCTAssertEqual(assessment.score, 0)
        XCTAssertNil(assessment.span)
    }

    func testAFlippedPolarityIsAConflictEvenAtHighOverlap() {
        let assessment = scorer.assess(
            claim: "The Free tier includes automated backups.",
            against: Fixtures.backups
        )
        XCTAssertGreaterThan(assessment.score, 0.7)
        XCTAssertEqual(assessment.conflict, .polarity)
    }

    func testAQuantityTheSourceDoesNotCarryIsAConflict() {
        let assessment = scorer.assess(
            claim: "The Free tier includes 10 GB of storage.",
            against: Fixtures.plans
        )
        XCTAssertEqual(assessment.conflict, .quantity(claim: "10", source: "2"))
    }

    func testAQuantityIsNotAConflictWhenTheSourceStatesNoNumberAtAll() {
        let assessment = scorer.assess(
            claim: "Priority support covers 3 regions.",
            against: Fixtures.support
        )
        XCTAssertNil(assessment.conflict)
    }

    func testNumbersThatMatchAreNotAConflict() {
        let assessment = scorer.assess(
            claim: "The Pro tier includes 100 GB of storage.",
            against: Fixtures.plans
        )
        XCTAssertNil(assessment.conflict)
    }
}

final class GroundingPolicyTests: XCTestCase {
    func testThresholdsMustBeFractionsAndMustNotCross() {
        XCTAssertThrowsError(try Fixtures.policy(support: 1.2)) {
            XCTAssertEqual($0 as? GroundingError, .thresholdOutOfRange(1.2))
        }
        XCTAssertThrowsError(try Fixtures.policy(partial: -0.1)) {
            XCTAssertEqual($0 as? GroundingError, .thresholdOutOfRange(-0.1))
        }
        XCTAssertThrowsError(try Fixtures.policy(support: 0.3, partial: 0.6)) {
            XCTAssertEqual(
                $0 as? GroundingError,
                .thresholdsOutOfOrder(support: 0.3, partial: 0.6)
            )
        }
        XCTAssertThrowsError(try Fixtures.policy(maxUnsupported: -1)) {
            XCTAssertEqual($0 as? GroundingError, .negativeAllowance(-1))
        }
    }

    func testAValidPolicyKeepsWhatItWasGiven() throws {
        let policy = try Fixtures.policy(
            support: 0.8,
            partial: 0.5,
            requiresCitations: false,
            allowsPartialSupport: true,
            maxUnsupported: 2,
            disposition: .strip
        )
        XCTAssertEqual(policy.supportThreshold, 0.8)
        XCTAssertEqual(policy.partialThreshold, 0.5)
        XCTAssertFalse(policy.requiresCitations)
        XCTAssertTrue(policy.allowsPartialSupport)
        XCTAssertEqual(policy.maxUnsupportedClaims, 2)
        XCTAssertEqual(policy.disposition, .strip)
    }

    func testThePresetsDifferOnlyInWhatTheyDoAboutAFailure() {
        XCTAssertEqual(GroundingPolicy.strict.disposition, .refuse)
        XCTAssertEqual(GroundingPolicy.stripping.disposition, .strip)
        XCTAssertEqual(GroundingPolicy.annotating.disposition, .annotate)
        XCTAssertEqual(GroundingPolicy.strict.supportThreshold, 0.7)
        XCTAssertEqual(GroundingPolicy.strict.partialThreshold, 0.4)
        XCTAssertEqual(GroundingPolicy.strict.maxUnsupportedClaims, 0)
        XCTAssertTrue(GroundingPolicy.stripping.requiresCitations)
        XCTAssertFalse(GroundingPolicy.annotating.allowsPartialSupport)
    }
}
