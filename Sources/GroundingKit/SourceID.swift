import Foundation

/// The identifier a retrieved document is known by, both in the evidence set and in the
/// `[marker]` an answer cites it with.
///
/// The identifier is trimmed on the way in so that `[ doc-1 ]` and `[doc-1]` name the same
/// document. Emptiness is *not* rejected here — it is rejected by ``EvidenceSet``, which is the
/// one place where the whole set of identifiers can be judged at once.
public struct SourceID: Sendable, Hashable, Comparable, CustomStringConvertible {
    public let rawValue: String

    public init(_ rawValue: String) {
        self.rawValue = rawValue.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    public func isEmpty() -> Bool {
        rawValue.isEmpty
    }

    public var description: String { rawValue }

    public static func < (lhs: SourceID, rhs: SourceID) -> Bool {
        lhs.rawValue < rhs.rawValue
    }
}
