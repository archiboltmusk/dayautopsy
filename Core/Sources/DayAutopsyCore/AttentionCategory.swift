import Foundation

public enum AttentionCategory: String, Codable, CaseIterable, Sendable {
    case deepFocus = "deep_focus"
    case neutralUtility = "neutral_utility"
    case drift = "drift"

    public var displayName: String {
        switch self {
        case .deepFocus:
            return "Deep Focus"
        case .neutralUtility:
            return "Neutral Utility"
        case .drift:
            return "Drift"
        }
    }

    public var shortLabel: String {
        switch self {
        case .deepFocus:
            return "Focus"
        case .neutralUtility:
            return "Neutral"
        case .drift:
            return "Drift"
        }
    }
}
