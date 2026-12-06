import Foundation

public enum DetectionSensitivity: String, Codable, CaseIterable, Identifiable, Sendable {
    case hybrid
    case stepsOnly
    case posture

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .hybrid: return "Smart Hybrid"
        case .stepsOnly: return "Steps Only"
        case .posture: return "Posture & Rise"
        }
    }

    public var summary: String {
        switch self {
        case .hybrid:
            return "Detects walking steps or a sit-to-stand posture change."
        case .stepsOnly:
            return "Waits for a few walking steps to prevent false triggers."
        case .posture:
            return "Detects standing up even while staying still at a desk."
        }
    }

    public var requiredStepCount: Int {
        switch self {
        case .hybrid: return 3
        case .stepsOnly: return 4
        case .posture: return 999
        }
    }

    public var requiredPostureAccelG: Double {
        switch self {
        case .hybrid: return 0.35
        case .stepsOnly: return 999.0
        case .posture: return 0.28
        }
    }

    public var requiredDownwardWristDot: Double {
        switch self {
        case .hybrid: return 0.55
        case .stepsOnly: return 999.0
        case .posture: return 0.48
        }
    }

    public var requiredAltitudeRiseMeters: Double {
        switch self {
        case .hybrid: return 0.30
        case .stepsOnly: return 999.0
        case .posture: return 0.24
        }
    }
}
