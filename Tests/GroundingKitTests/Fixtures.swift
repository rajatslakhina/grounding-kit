import Foundation
import GroundingKit

enum Fixtures {
    static let plans = SourceDocument(
        id: SourceID("doc-plans"),
        title: "Plans",
        text: """
            The Free tier includes 2 GB of storage and one project. \
            The Pro tier includes 100 GB of storage and unlimited projects.
            """
    )

    static let backups = SourceDocument(
        id: SourceID("doc-backups"),
        title: "Backups",
        text: """
            Automated backups run nightly for Pro accounts. \
            The Free tier does not include automated backups.
            """
    )

    static let support = SourceDocument(
        id: SourceID("doc-support"),
        text: "Priority support is available to Enterprise customers only."
    )

    static func knowledgeBase() throws -> EvidenceSet {
        try EvidenceSet([plans, backups, support])
    }

    static func single(_ text: String, id: String = "doc-1") throws -> EvidenceSet {
        try EvidenceSet([SourceDocument(id: SourceID(id), text: text)])
    }

    static func policy(
        support: Double = 0.7,
        partial: Double = 0.4,
        requiresCitations: Bool = true,
        allowsPartialSupport: Bool = false,
        maxUnsupported: Int = 0,
        disposition: GroundingPolicy.Disposition = .refuse
    ) throws -> GroundingPolicy {
        try GroundingPolicy(
            supportThreshold: support,
            partialThreshold: partial,
            requiresCitations: requiresCitations,
            allowsPartialSupport: allowsPartialSupport,
            maxUnsupportedClaims: maxUnsupported,
            disposition: disposition
        )
    }
}

/// Reports a high score with no span at all, which is the one shape a real scorer must never be
/// trusted on: a number without a quotable passage is not evidence.
struct SpanlessScorer: ClaimSupportScoring {
    func assess(claim: String, against source: SourceDocument) -> SourceAssessment {
        SourceAssessment(sourceID: source.id, score: 0.99, span: nil, conflict: nil)
    }
}

/// Splits on `|` so a test can control claim boundaries without depending on punctuation rules.
struct PipeSegmenter: ClaimSegmenting {
    func claims(in answer: String) -> [Claim] {
        answer.split(separator: "|").enumerated().map { index, part in
            let text = part.trimmingCharacters(in: .whitespaces)
            return Claim(
                id: "p\(index + 1)",
                text: text,
                rawText: text,
                citations: [],
                span: TextSpan(offset: 0, length: text.count, text: text)
            )
        }
    }
}
