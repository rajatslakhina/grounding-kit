import GroundingKit

@main
enum GroundingDemo {
    static func main() async {
        print("GroundingKit - an answer is a claim about the sources, not a fact")

        do {
            let evidence = try knowledgeBase()
            let verifier = GroundingVerifier()
            try await groundedAnswer(verifier, evidence)
            try await citationsGoWrong(verifier, evidence)
            try await sourcesSayOtherwise(verifier, evidence)
            try await threeDispositions(verifier, evidence)
            await summary(verifier)
        } catch {
            print("unexpected: \(error)")
        }
    }

    static func knowledgeBase() throws -> EvidenceSet {
        try EvidenceSet([
            SourceDocument(
                id: SourceID("doc-plans"),
                title: "Plans",
                text: """
                    The Free tier includes 2 GB of storage and one project. \
                    The Pro tier includes 100 GB of storage and unlimited projects. \
                    Pro accounts are billed monthly.
                    """
            ),
            SourceDocument(
                id: SourceID("doc-backups"),
                title: "Backups",
                text: """
                    Automated backups run nightly for Pro accounts. \
                    Backups are retained for 30 days. \
                    The Free tier does not include automated backups.
                    """
            ),
            SourceDocument(
                id: SourceID("doc-support"),
                title: "Support",
                text: "Priority support is available to Enterprise customers only."
            )
        ])
    }

    // MARK: - 1

    static func groundedAnswer(_ verifier: GroundingVerifier, _ evidence: EvidenceSet) async throws {
        section("1. A grounded answer, and the span that proves it")
        let answer = """
            The Free tier includes 2 GB of storage [doc-plans]. \
            Automated backups run nightly for Pro accounts [doc-backups].
            """
        let report = try await verifier.verify(answer: answer, against: evidence, at: 1)
        print("  decision: \(report.decision.kind().rawValue)")
        for verdict in report.verdicts {
            print("  \(verdict.claim.id) \(verdict.level.rawValue) "
                + "\(percent(verdict.support.score)) cites \(list(verdict.claim.citations))")
            if let span = verdict.evidence() {
                print("      \(verdict.support.sourceID) "
                    + "@\(span.offset)..<\(span.endOffset()) \"\(span.text)\"")
            }
        }
        print("  grounded \(percent(report.groundedFraction()))"
            + "  used \(list(report.usedSources))  unused \(list(report.unusedSources))")
    }

    // MARK: - 2

    static func citationsGoWrong(
        _ verifier: GroundingVerifier,
        _ evidence: EvidenceSet
    ) async throws {
        section("2. Two different citation failures, told apart")
        let answer = """
            The Pro tier includes 100 GB of storage [doc-plans]. \
            Backups are retained for 30 days [doc-9]. \
            Priority support is included with every paid plan [doc-support].
            """
        let report = try await verifier.verify(answer: answer, against: evidence, at: 2)
        for verdict in report.verdicts {
            print("  \(verdict.claim.id) \(verdict.level.rawValue) "
                + "\(percent(verdict.support.score)) -> \(describe(verdict.citationIssues))")
        }
        print("  decision: \(report.decision.kind().rawValue)")
        for violation in report.violations {
            print("      \(violation)")
        }
    }

    // MARK: - 3

    static func sourcesSayOtherwise(
        _ verifier: GroundingVerifier,
        _ evidence: EvidenceSet
    ) async throws {
        section("3. Contradicted is not unsupported")
        let answer = """
            The Free tier includes 10 GB of storage [doc-plans]. \
            The Free tier includes automated backups [doc-backups].
            """
        let report = try await verifier.verify(answer: answer, against: evidence, at: 3)
        for verdict in report.verdicts {
            let conflict = verdict.support.conflict
            print("  \(verdict.claim.id) \(verdict.level.rawValue) "
                + "\(percent(verdict.support.score)) conflict \(describe(conflict))")
            if let span = verdict.evidence() {
                print("      source says \"\(span.text)\"")
            }
        }
        print("  decision: \(report.decision.kind().rawValue), "
            + "\(report.violations.count) violation(s)")
    }

    // MARK: - 4

    static func threeDispositions(
        _ verifier: GroundingVerifier,
        _ evidence: EvidenceSet
    ) async throws {
        section("4. One answer, three dispositions")
        let answer = """
            The Pro tier includes 100 GB of storage [doc-plans].
            ---
            Enterprise customers get a dedicated account manager.
            """
        let refused = try await verifier.verify(
            answer: answer, against: evidence, policy: .strict, at: 4
        )
        print("  levels: " + refused.verdicts
            .map { "\($0.claim.id)=\($0.level.rawValue)" }.joined(separator: " "))
        print("  refuse   -> \(refused.decision.kind().rawValue), "
            + "\(refused.violations.count) violation(s)")

        let stripped = try await verifier.verify(
            answer: answer, against: evidence, policy: .stripping, at: 5
        )
        if case .revised(let text, let removed) = stripped.decision {
            print("  strip    -> removed \(list(removed)): \"\(text)\"")
        }

        let annotated = try await verifier.verify(
            answer: answer, against: evidence, policy: .annotating, at: 6
        )
        if case .annotated(let text) = annotated.decision {
            print("  annotate -> \"\(text)\"")
        }
    }

    // MARK: - 5

    static func summary(_ verifier: GroundingVerifier) async {
        section("5. Totals")
        let stats = await verifier.statistics()
        let levels = SupportLevel.allCases
            .map { "\($0.rawValue) \(stats.count(of: $0))" }
            .joined(separator: ", ")
        print("  answers \(stats.answersVerified), claims \(stats.claimsChecked), "
            + "citation issues \(stats.citationIssues)")
        print("  \(levels)")
        let decisions = GroundingDecision.Kind.allCases
            .map { "\($0.rawValue) \(stats.count(of: $0))" }
            .joined(separator: ", ")
        print("  \(decisions)")
        let events = await verifier.events()
        print("  \(events.count) events, last: \(events[events.count - 1])")
    }

    // MARK: - Rendering

    static func section(_ title: String) {
        print("")
        print(title)
    }

    static func percent(_ value: Double) -> String {
        "\(Int((value * 100).rounded()))%"
    }

    static func list(_ values: [SourceID]) -> String {
        values.isEmpty ? "none" : values.map(\.rawValue).joined(separator: ",")
    }

    static func list(_ values: [String]) -> String {
        values.isEmpty ? "none" : values.joined(separator: ",")
    }

    static func describe(_ issues: [CitationIssue]) -> String {
        issues.isEmpty ? "citations ok" : issues.map { "\($0)" }.joined(separator: ", ")
    }

    static func describe(_ conflict: SupportConflict?) -> String {
        guard let conflict else { return "none" }
        return "\(conflict)"
    }
}
