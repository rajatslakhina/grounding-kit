/// How an answer is broken into the units that get a verdict each.
///
/// Segmentation is a seam because it is the one part of grounding that is genuinely
/// domain-specific: legal text, clinical notes and chat replies all draw claim boundaries
/// differently, and a package that hard-coded one of them would be wrong everywhere else.
public protocol ClaimSegmenting: Sendable {
    func claims(in answer: String) -> [Claim]
}
