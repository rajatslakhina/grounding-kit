/// What the policy decided to do with the answer.
public enum GroundingDecision: Sendable, Equatable {
    case accepted
    case revised(answer: String, removed: [String])
    case annotated(answer: String)
    case refused(violations: [GroundingViolation])

    /// A stable label for statistics and events, so neither has to carry the payload.
    public enum Kind: String, Sendable, Equatable, CaseIterable {
        case accepted
        case revised
        case annotated
        case refused
    }

    public func kind() -> Kind {
        switch self {
        case .accepted: return .accepted
        case .revised: return .revised
        case .annotated: return .annotated
        case .refused: return .refused
        }
    }

    /// The text a caller may publish, or `nil` when the decision was to publish nothing.
    public func publishableAnswer() -> String? {
        switch self {
        case .accepted, .refused: return nil
        case .revised(let answer, _), .annotated(let answer): return answer
        }
    }
}
