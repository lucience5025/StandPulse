import Foundation
import XCTest
@testable import StandPulse

final class StandDetectionClassifierTests: XCTestCase {
    func testHybridDetectsStepsAndIgnoresSingleBump() {
        let classifier = StandDetectionClassifier()
        let base = Date()

        // Single brief wrist jitter should not trigger
        let jitter = MotionSample(
            timestamp: base,
            stepsSinceReminder: 1,
            isWalkingOrRunning: false,
            activityConfidenceHighOrMedium: true,
            verticalUserAccelG: 0.42,
            downwardWristDotProduct: 0.25
        )
        XCTAssertFalse(classifier.evaluate(sample: jitter, sensitivity: .hybrid))

        // Walking 3+ steps triggers hybrid detection
        let walking = MotionSample(
            timestamp: base.addingTimeInterval(2),
            stepsSinceReminder: 3,
            isWalkingOrRunning: true,
            activityConfidenceHighOrMedium: true
        )
        XCTAssertTrue(classifier.evaluate(sample: walking, sensitivity: .hybrid))
    }

    func testStepsOnlyIgnoresPurePostureChange() {
        let classifier = StandDetectionClassifier()
        let base = Date()

        let posture1 = MotionSample(
            timestamp: base,
            stepsSinceReminder: 0,
            verticalUserAccelG: 0.45,
            downwardWristDotProduct: 0.80,
            relativeAltitudeMeters: 0.45
        )
        let posture2 = MotionSample(
            timestamp: base.addingTimeInterval(0.4),
            stepsSinceReminder: 0,
            verticalUserAccelG: 0.40,
            downwardWristDotProduct: 0.85,
            relativeAltitudeMeters: 0.50
        )

        XCTAssertFalse(classifier.evaluate(sample: posture1, sensitivity: .stepsOnly))
        XCTAssertFalse(classifier.evaluate(sample: posture2, sensitivity: .stepsOnly))
    }

    func testPostureDetectsStandingAtDeskWithoutSteps() {
        let classifier = StandDetectionClassifier()
        let base = Date()

        let rise1 = MotionSample(
            timestamp: base,
            stepsSinceReminder: 0,
            verticalUserAccelG: 0.35,
            downwardWristDotProduct: 0.65,
            relativeAltitudeMeters: 0.10
        )
        let rise2 = MotionSample(
            timestamp: base.addingTimeInterval(0.4),
            stepsSinceReminder: 0,
            verticalUserAccelG: 0.12,
            downwardWristDotProduct: 0.72,
            relativeAltitudeMeters: 0.35
        )

        XCTAssertFalse(classifier.evaluate(sample: rise1, sensitivity: .posture))
        XCTAssertTrue(classifier.evaluate(sample: rise2, sensitivity: .posture))

        // Reset clears prior posture momentum
        classifier.reset()
        let afterReset = MotionSample(
            timestamp: base.addingTimeInterval(10),
            stepsSinceReminder: 0,
            verticalUserAccelG: 0.05,
            downwardWristDotProduct: 0.72,
            relativeAltitudeMeters: 0.05
        )
        XCTAssertFalse(classifier.evaluate(sample: afterReset, sensitivity: .posture))
    }
}
