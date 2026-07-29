import XCTest
import GroundingKit

final class VerifierTests: XCTestCase {
    func testAnEmptyAnswerIsAWiringMistakeNotAnUngroundedOne() async throws {
        let verifier = GroundingVerifier()
        let evidence = try Fixtures.knowledgeBase()
        for answer in ["", "   \n  "] {
            do {
                _ = try await verifier.verify(answer: answer, against: evidence, at: 0)
                XCTFail("expected a refusal for \"\(answer)\"")
            } catch {
                XCTAssertEqual(error as? GroundingError, .emptyAnswer)
            }
        }
    }

    func testAGroundedCitedAnswerIsAcceptedWithASpanPerClaim() async throws {
        let verifier = GroundingVerifier()
        let report = try await verifier.verify(
            answer: """
                The Free tier includes 2 GB of storage [doc-plans]. \
                Automated backups run nightly for Pro accounts [doc-backups].
                """,
            against: Fixtures.knowledgeBase(),
            at: 1
        )
        XCTAssertEqual(report.decision, .accepted)
        XCTAssertEqual(report.claimCount(), 2)
        XCTAssertEqual(report.count(of: .supported), 2)
        XCTAssertEqual(report.groundedFraction(), 1.0)
        XCTAssertTrue(report.violations.isEmpty)
        XCTAssertNotNil(report.verdicts[0].evidence())
        XCTAssertEqual(report.usedSources, [SourceID("doc-plans"), SourceID("doc-backups")])
        XCTAssertEqual(report.unusedSources, [SourceID("doc-support")])
    }

    func testAnInventedSourceIsToldApartFromOneThatDoesNotSupport() async throws {
        let report = try await GroundingVerifier().verify(
            answer: """
                The Free tier includes 2 GB of storage [doc-9]. \
                The Pro tier includes 100 GB of storage [doc-support].
                """,
            against: Fixtures.knowledgeBase(),
            at: 2
        )
        XCTAssertEqual(report.verdicts[0].citationIssues, [.unknownSource(SourceID("doc-9"))])
        XCTAssertEqual(
            report.verdicts[1].citationIssues,
            [.citationDoesNotSupport(SourceID("doc-support"))]
        )
        XCTAssertEqual(report.count(of: .supported), 2, "both grounded, only mis-attributed")
        XCTAssertEqual(report.decision.kind(), .refused)
    }

    func testAnAssertionWithoutACitationIsFlaggedOnlyWhenThePolicyAsksForOne() async throws {
        let answer = "The Free tier includes 2 GB of storage."
        let evidence = try Fixtures.knowledgeBase()

        let strict = try await GroundingVerifier().verify(
            answer: answer, against: evidence, policy: .strict, at: 3
        )
        XCTAssertEqual(strict.verdicts[0].citationIssues, [.missingCitation])

        let relaxed = try await GroundingVerifier().verify(
            answer: answer,
            against: evidence,
            policy: Fixtures.policy(requiresCitations: false),
            at: 3
        )
        XCTAssertTrue(relaxed.verdicts[0].citationIssues.isEmpty)
        XCTAssertEqual(relaxed.decision, .accepted)
    }

    func testASourceThatSaysOtherwiseIsContradictedNotUnsupported() async throws {
        let report = try await GroundingVerifier().verify(
            answer: """
                The Free tier includes 10 GB of storage [doc-plans]. \
                The Free tier includes automated backups [doc-backups].
                """,
            against: Fixtures.knowledgeBase(),
            at: 4
        )
        XCTAssertEqual(report.count(of: .contradicted), 2)
        XCTAssertEqual(report.count(of: .unsupported), 0)
        XCTAssertTrue(report.violations.contains(
            .contradictedClaim(claimID: "c1", source: SourceID("doc-plans"))
        ))
        XCTAssertTrue(report.violations.contains(
            .contradictedClaim(claimID: "c2", source: SourceID("doc-backups"))
        ))
        XCTAssertTrue(report.usedSources.isEmpty, "a refuted claim does not use its source")
    }

    func testPartialSupportIsItsOwnLevelAndItsOwnDecision() async throws {
        let evidence = try Fixtures.single("alpha beta gamma.")
        let answer = "alpha beta delta epsilon [doc-1]."

        let refused = try await GroundingVerifier().verify(
            answer: answer, against: evidence, at: 5
        )
        XCTAssertEqual(refused.count(of: .partiallySupported), 1)
        XCTAssertTrue(refused.violations.contains(.partialSupportNotAllowed(claimID: "c1")))

        let allowed = try await GroundingVerifier().verify(
            answer: answer,
            against: evidence,
            policy: Fixtures.policy(allowsPartialSupport: true),
            at: 5
        )
        XCTAssertEqual(allowed.count(of: .partiallySupported), 1)
        XCTAssertEqual(allowed.decision, .accepted)
        XCTAssertEqual(allowed.usedSources, [SourceID("doc-1")])
        XCTAssertEqual(allowed.groundedFraction(), 0, "partial support is not support")
    }

    func testAScoreWithoutAQuotablePassageIsNotSupport() async throws {
        let verifier = GroundingVerifier(scorer: SpanlessScorer())
        let report = try await verifier.verify(
            answer: "Anything at all [doc-1].",
            against: Fixtures.single("some text."),
            at: 6
        )
        XCTAssertEqual(report.verdicts[0].level, .unsupported)
        XCTAssertEqual(report.verdicts[0].support.score, 0.99)
    }

    func testTheUnsupportedAllowanceIsABudgetForTheWholeAnswer() async throws {
        let evidence = try Fixtures.knowledgeBase()
        let answer = "Zebras outrun quicksand [doc-plans]."

        let withinBudget = try await GroundingVerifier().verify(
            answer: answer,
            against: evidence,
            policy: Fixtures.policy(maxUnsupported: 1),
            at: 7
        )
        XCTAssertEqual(withinBudget.count(of: .unsupported), 1)
        XCTAssertFalse(withinBudget.violations.contains(.unsupportedClaim(claimID: "c1")))

        let overBudget = try await GroundingVerifier().verify(
            answer: answer, against: evidence, at: 7
        )
        XCTAssertTrue(overBudget.violations.contains(.unsupportedClaim(claimID: "c1")))
    }

    func testASegmentThatAssertsNothingIsNamedRatherThanFailed() async throws {
        let report = try await GroundingVerifier().verify(
            answer: "---", against: Fixtures.knowledgeBase(), at: 8
        )
        XCTAssertEqual(report.verdicts[0].level, .notEvaluable)
        XCTAssertTrue(report.verdicts[0].citationIssues.isEmpty)
        XCTAssertEqual(report.decision, .accepted)
        XCTAssertEqual(report.groundedFraction(), 0, "nothing checkable means nothing grounded")
    }

    func testStrippingRemovesEveryClaimAViolationNames() async throws {
        let report = try await GroundingVerifier().verify(
            answer: """
                The Free tier includes 2 GB of storage [doc-plans]. \
                Zebras outrun quicksand.
                """,
            against: Fixtures.knowledgeBase(),
            policy: .stripping,
            at: 9
        )
        XCTAssertEqual(
            report.decision,
            .revised(
                answer: "The Free tier includes 2 GB of storage [doc-plans].",
                removed: ["c2"]
            )
        )
        XCTAssertEqual(report.decision.publishableAnswer()?.isEmpty, false)
    }

    func testStrippingEverythingRefusesRatherThanPublishingNothing() async throws {
        let report = try await GroundingVerifier().verify(
            answer: "Zebras outrun quicksand.",
            against: Fixtures.knowledgeBase(),
            policy: .stripping,
            at: 10
        )
        XCTAssertEqual(report.decision.kind(), .refused)
    }

    func testAnnotatingMarksTheOffendingClaimsInPlace() async throws {
        let report = try await GroundingVerifier().verify(
            answer: """
                The Free tier includes 2 GB of storage [doc-plans]. \
                Zebras outrun quicksand.
                """,
            against: Fixtures.knowledgeBase(),
            policy: .annotating,
            at: 11
        )
        XCTAssertEqual(
            report.decision.publishableAnswer(),
            "The Free tier includes 2 GB of storage [doc-plans]. "
                + "Zebras outrun quicksand. [unsupported]"
        )
    }

    func testACustomSegmenterDecidesWhatAClaimIs() async throws {
        let verifier = GroundingVerifier(segmenter: PipeSegmenter())
        let report = try await verifier.verify(
            answer: "alpha beta gamma | zebras outrun quicksand",
            against: Fixtures.single("alpha beta gamma."),
            policy: Fixtures.policy(requiresCitations: false),
            at: 12
        )
        XCTAssertEqual(report.verdicts.map(\.claim.id), ["p1", "p2"])
        XCTAssertEqual(report.verdicts.map(\.level), [.supported, .unsupported])
    }

    func testTheSameSourceIsCountedAsUsedOnlyOnce() async throws {
        let report = try await GroundingVerifier().verify(
            answer: """
                The Free tier includes 2 GB of storage [doc-plans]. \
                The Pro tier includes 100 GB of storage [doc-plans].
                """,
            against: Fixtures.knowledgeBase(),
            at: 13
        )
        XCTAssertEqual(report.usedSources, [SourceID("doc-plans")])
        XCTAssertEqual(report.unusedSources.count, 2)
    }

    func testTheTrailRecordsEveryAssessmentFlagAndDecision() async throws {
        let verifier = GroundingVerifier()
        _ = try await verifier.verify(
            answer: "The Free tier includes 2 GB of storage [doc-9].",
            against: Fixtures.knowledgeBase(),
            at: 14
        )
        let events = await verifier.events()
        XCTAssertEqual(events.map(\.sequence), [1, 2, 3, 4])
        XCTAssertTrue(events.allSatisfy { $0.tick == 14 })
        XCTAssertEqual(events[0].kind, .verificationStarted(claims: 1, sources: 3))
        XCTAssertEqual(
            events[1].kind,
            .claimAssessed(
                claimID: "c1",
                level: .supported,
                source: SourceID("doc-plans"),
                score: 1.0
            )
        )
        XCTAssertEqual(
            events[2].kind,
            .citationFlagged(claimID: "c1", issue: .unknownSource(SourceID("doc-9")))
        )
        XCTAssertEqual(events[3].kind, .decisionReached(.refused, violations: 1))
    }

    func testStatisticsAccumulateAcrossAnswers() async throws {
        let verifier = GroundingVerifier()
        let evidence = try Fixtures.knowledgeBase()
        _ = try await verifier.verify(
            answer: "The Free tier includes 2 GB of storage [doc-plans].",
            against: evidence,
            at: 15
        )
        _ = try await verifier.verify(
            answer: "Zebras outrun quicksand [doc-9].",
            against: evidence,
            at: 16
        )
        let stats = await verifier.statistics()
        XCTAssertEqual(stats.answersVerified, 2)
        XCTAssertEqual(stats.claimsChecked, 2)
        XCTAssertEqual(stats.citationIssues, 1)
        XCTAssertEqual(stats.count(of: SupportLevel.supported), 1)
        XCTAssertEqual(stats.count(of: SupportLevel.unsupported), 1)
        XCTAssertEqual(stats.count(of: GroundingDecision.Kind.accepted), 1)
        XCTAssertEqual(stats.count(of: GroundingDecision.Kind.refused), 1)
    }

    func testAReportFiltersItsVerdictsByLevel() async throws {
        let report = try await GroundingVerifier().verify(
            answer: """
                The Free tier includes 2 GB of storage [doc-plans]. \
                Zebras outrun quicksand [doc-plans].
                """,
            against: Fixtures.knowledgeBase(),
            at: 17
        )
        XCTAssertEqual(report.verdicts(at: .supported).map(\.claim.id), ["c1"])
        XCTAssertEqual(report.verdicts(at: .unsupported).map(\.claim.id), ["c2"])
        XCTAssertEqual(report.groundedFraction(), 0.5)
    }
}
