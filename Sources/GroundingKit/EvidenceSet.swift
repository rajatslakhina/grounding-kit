/// The documents that were actually put in front of the model.
///
/// Three things are refused at construction rather than discovered later:
///
/// - An **empty** set. Verifying an answer against nothing would mark every claim unsupported,
///   which renders a retrieval outage as a hallucinating model. That is the wrong bug to go and
///   look for, so the wiring mistake is thrown instead.
/// - An **empty identifier**, which could never be cited unambiguously.
/// - A **duplicate identifier**, which would make `[doc-1]` mean two different passages.
public struct EvidenceSet: Sendable, Equatable {
    public let documents: [SourceDocument]

    public init(_ documents: [SourceDocument]) throws {
        guard !documents.isEmpty else { throw GroundingError.emptyEvidence }
        var seen: Set<SourceID> = []
        for document in documents {
            guard !document.id.isEmpty() else { throw GroundingError.emptySourceID }
            guard seen.insert(document.id).inserted else {
                throw GroundingError.duplicateSource(document.id)
            }
        }
        self.documents = documents
    }

    public func document(_ id: SourceID) -> SourceDocument? {
        documents.first { $0.id == id }
    }

    public func contains(_ id: SourceID) -> Bool {
        document(id) != nil
    }

    public func identifiers() -> [SourceID] {
        documents.map(\.id)
    }

    public func count() -> Int {
        documents.count
    }
}
