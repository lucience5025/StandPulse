import Foundation

public struct MotionSample: Equatable, Sendable {
    public var timestamp: Date
    public var stepsSinceReminder: Int
    public var isWalkingOrRunning: Bool
    public var activityConfidenceHighOrMedium: Bool
    /// Net upward acceleration magnitude in g's (positive = upward rise impulse).
    public var verticalUserAccelG: Double
    /// Alignment of watch/forearm pointing toward ground when standing upright (0...1).
    public var downwardWristDotProduct: Double
    /// Relative altitude change in meters since reminder started, if barometer available.
    public var relativeAltitudeMeters: Double?

    public init(
        timestamp: Date = Date(),
        stepsSinceReminder: Int = 0,
        isWalkingOrRunning: Bool = false,
        activityConfidenceHighOrMedium: Bool = false,
        verticalUserAccelG: Double = 0.0,
        downwardWristDotProduct: Double = 0.0,
        relativeAltitudeMeters: Double? = nil
    ) {
        self.timestamp = timestamp
        self.stepsSinceReminder = stepsSinceReminder
        self.isWalkingOrRunning = isWalkingOrRunning
        self.activityConfidenceHighOrMedium = activityConfidenceHighOrMedium
        self.verticalUserAccelG = verticalUserAccelG
        self.downwardWristDotProduct = downwardWristDotProduct
        self.relativeAltitudeMeters = relativeAltitudeMeters
    }
}

public final class StandDetectionClassifier {
    private var consecutiveWalkingSamples = 0
    private var consecutivePostureSamples = 0
    private var lastRisePulseDate: Date?

    public init() {}

    public func reset() {
        consecutiveWalkingSamples = 0
        consecutivePostureSamples = 0
        lastRisePulseDate = nil
    }

    public func evaluate(
        sample: MotionSample,
        sensitivity: DetectionSensitivity
    ) -> Bool {
        // Track walking/running continuity
        if sample.isWalkingOrRunning && sample.activityConfidenceHighOrMedium {
            consecutiveWalkingSamples += 1
        } else {
            consecutiveWalkingSamples = 0
        }

        // Track sit-to-stand posture + rise pulse
        if sample.verticalUserAccelG >= sensitivity.requiredPostureAccelG {
            lastRisePulseDate = sample.timestamp
        }

        let hasRecentRisePulse: Bool
        if let pulseDate = lastRisePulseDate {
            hasRecentRisePulse = sample.timestamp.timeIntervalSince(pulseDate) <= 3.5
        } else {
            hasRecentRisePulse = false
        }

        let postureMatched =
            (sample.verticalUserAccelG >= sensitivity.requiredPostureAccelG &&
             sample.downwardWristDotProduct >= sensitivity.requiredDownwardWristDot) ||
            (hasRecentRisePulse && sample.downwardWristDotProduct >= sensitivity.requiredDownwardWristDot)

        if postureMatched {
            consecutivePostureSamples += 1
        } else {
            consecutivePostureSamples = 0
        }

        let altitudeRiseMatched =
            (sample.relativeAltitudeMeters ?? 0.0) >= sensitivity.requiredAltitudeRiseMeters &&
            (sample.verticalUserAccelG >= 0.15 || sample.downwardWristDotProduct >= 0.45)

        let stepsDetected =
            sample.stepsSinceReminder >= sensitivity.requiredStepCount ||
            consecutiveWalkingSamples >= 2

        let postureDetected =
            consecutivePostureSamples >= 2 || altitudeRiseMatched

        switch sensitivity {
        case .stepsOnly:
            return stepsDetected
        case .posture:
            return postureDetected
        case .hybrid:
            return stepsDetected || postureDetected
        }
    }
}
