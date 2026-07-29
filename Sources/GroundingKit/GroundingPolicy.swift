/// What counts as good enough, and what to do when it is not.
///
/// The default is ``strict``: everything must be supported and cited, and an answer that is not
/// gets refused rather than quietly published with a warning attached. Grounding checks that
/// default to permissive are checks nobody notices failing.
public struct GroundingPolicy: Sendable, Equatable {
    /// What happens to an answer that violates the policy.
    public enum Disposition: String, Sendable, Equatable, CaseIterable {
        /// Return the violations and publish nothing.
        case refuse
        /// Remove the offending claims and return what is left.
        case strip
        /// Keep the answer whole and mark the offending claims in place.
        case annotate
    }

    public let supportThreshold: Double
    public let partialThreshold: Double
    public let requiresCitations: Bool
    public let allowsPartialSupport: Bool
    public let maxUnsupportedClaims: Int
    public let disposition: Disposition

    public init(
        supportThreshold: Double = 0.7,
        partialThreshold: Double = 0.4,
        requiresCitations: Bool = true,
        allowsPartialSupport: Bool = false,
        maxUnsupportedClaims: Int = 0,
        disposition: Disposition = .refuse
    ) throws {
        for threshold in [supportThreshold, partialThreshold] where !(0...1).contains(threshold) {
            throw GroundingError.thresholdOutOfRange(threshold)
        }
        guard partialThreshold <= supportThreshold else {
            throw GroundingError.thresholdsOutOfOrder(
                support: supportThreshold,
                partial: partialThreshold
            )
        }
        guard maxUnsupportedClaims >= 0 else {
            throw GroundingError.negativeAllowance(maxUnsupportedClaims)
        }
        self.init(
            unchecked: supportThreshold,
            partialThreshold,
            requiresCitations,
            allowsPartialSupport,
            maxUnsupportedClaims,
            disposition
        )
    }

    private init(
        unchecked supportThreshold: Double,
        _ partialThreshold: Double,
        _ requiresCitations: Bool,
        _ allowsPartialSupport: Bool,
        _ maxUnsupportedClaims: Int,
        _ disposition: Disposition
    ) {
        self.supportThreshold = supportThreshold
        self.partialThreshold = partialThreshold
        self.requiresCitations = requiresCitations
        self.allowsPartialSupport = allowsPartialSupport
        self.maxUnsupportedClaims = maxUnsupportedClaims
        self.disposition = disposition
    }

    /// The score a cited source must reach for this policy to accept it as backing the claim.
    ///
    /// It follows `allowsPartialSupport` rather than always using ``supportThreshold``, because
    /// holding a *citation* to a stricter bar than the *answer* would report a mis-citation on a
    /// claim the same policy is happy to publish.
    public func acceptedScore() -> Double {
        allowsPartialSupport ? partialThreshold : supportThreshold
    }

    /// Every checkable claim supported and cited, nothing tolerated, nothing published.
    public static let strict = GroundingPolicy(unchecked: 0.7, 0.4, true, false, 0, .refuse)

    /// Publish what survives: offending claims are removed and the rest is returned.
    public static let stripping = GroundingPolicy(unchecked: 0.7, 0.4, true, false, 0, .strip)

    /// Show the reader what the checker found instead of deciding for them.
    public static let annotating = GroundingPolicy(unchecked: 0.7, 0.4, true, false, 0, .annotate)
}
