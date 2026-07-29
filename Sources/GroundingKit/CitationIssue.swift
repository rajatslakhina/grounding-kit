/// What is wrong with a claim's attribution, as distinct from its grounding.
///
/// A claim can be perfectly grounded and still mis-cited, and the two failures want different
/// responses: `unknownSource` means the model invented a document, `citationDoesNotSupport` means
/// it misread a real one.
public enum CitationIssue: Sendable, Equatable {
    /// The cited identifier was never in the evidence set.
    case unknownSource(SourceID)

    /// The cited document exists, but on its own it does not back the claim.
    case citationDoesNotSupport(SourceID)

    /// The claim asserts something and cites nothing, under a policy that requires citations.
    case missingCitation
}
