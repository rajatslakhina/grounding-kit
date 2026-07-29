/// Wiring and configuration mistakes, kept separate from anything the model did wrong.
///
/// Deliberately **not** `CustomStringConvertible`. Plain interpolation on an enum without that
/// conformance already reflects readably — `duplicateSource(doc-1)` — whereas a
/// `description { String(describing: self) }` shortcut on a type that *is*
/// `CustomStringConvertible` recurses until the stack runs out.
public enum GroundingError: Error, Equatable {
    case emptyEvidence
    case emptySourceID
    case duplicateSource(SourceID)
    case emptyAnswer
    case thresholdOutOfRange(Double)
    case thresholdsOutOfOrder(support: Double, partial: Double)
    case negativeAllowance(Int)
}
