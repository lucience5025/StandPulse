import CoreMotion
import Foundation

@MainActor
public final class CoreMotionStandDetector {
    public var onMotionSample: ((MotionSample) -> Void)?

    private let pedometer = CMPedometer()
    private let activityManager = CMMotionActivityManager()
    private let motionManager = CMMotionManager()
    private let altimeter = CMAltimeter()

    private var isMonitoring = false
    private var monitoringStartDate = Date()
    private var latestSteps = 0
    private var latestWalking = false
    private var latestConfidenceOk = false
    private var latestVerticalAccelG = 0.0
    private var latestDownwardDot = 0.0
    private var latestRelativeAltitude: Double?

    public init() {}

    public func setDetectionActive(_ active: Bool) {
        if active == isMonitoring { return }
        if active {
            startMonitoring()
        } else {
            stopMonitoring()
        }
    }

    private func startMonitoring() {
        isMonitoring = true
        monitoringStartDate = Date()
        latestSteps = 0
        latestWalking = false
        latestConfidenceOk = false
        latestVerticalAccelG = 0.0
        latestDownwardDot = 0.0
        latestRelativeAltitude = nil

        if CMPedometer.isStepCountingAvailable() {
            pedometer.startUpdates(from: monitoringStartDate) { [weak self] data, error in
                guard error == nil, let data else { return }
                let steps = data.numberOfSteps.intValue
                Task { @MainActor in
                    guard let self, self.isMonitoring else { return }
                    self.latestSteps = steps
                    self.emitSample()
                }
            }
        }

        if CMMotionActivityManager.isActivityAvailable() {
            activityManager.startActivityUpdates(to: .main) { [weak self] activity in
                guard let self, self.isMonitoring, let activity else { return }
                self.latestWalking = activity.walking || activity.running
                self.latestConfidenceOk = activity.confidence != .low
                self.emitSample()
            }
        }

        if motionManager.isDeviceMotionAvailable {
            motionManager.deviceMotionUpdateInterval = 0.2 // 5 Hz low-power sampling
            motionManager.startDeviceMotionUpdates(to: .main) { [weak self] motion, error in
                guard error == nil, let self, self.isMonitoring, let motion else { return }
                // Gravity unit vector in device coordinates; watch worn on wrist has arm hanging down -> watch crown/X or Y points toward gravity.
                let g = motion.gravity
                let ua = motion.userAcceleration
                // Upward acceleration opposite gravity vector: -(ua · g)
                let upwardAccel = -(ua.x * g.x + ua.y * g.y + ua.z * g.z)
                // Downward wrist alignment along watch case axis (x/y plane vertical when arm drops at side)
                let downwardAlignment = max(abs(g.x), abs(g.y))

                self.latestVerticalAccelG = upwardAccel
                self.latestDownwardDot = downwardAlignment
                self.emitSample()
            }
        }

        if CMAltimeter.isRelativeAltitudeAvailable() {
            altimeter.startRelativeAltitudeUpdates(to: .main) { [weak self] data, error in
                guard error == nil, let self, self.isMonitoring, let data else { return }
                self.latestRelativeAltitude = data.relativeAltitude.doubleValue
                self.emitSample()
            }
        }
    }

    private func stopMonitoring() {
        isMonitoring = false
        pedometer.stopUpdates()
        activityManager.stopActivityUpdates()
        motionManager.stopDeviceMotionUpdates()
        altimeter.stopRelativeAltitudeUpdates()
    }

    private func emitSample() {
        let sample = MotionSample(
            timestamp: Date(),
            stepsSinceReminder: latestSteps,
            isWalkingOrRunning: latestWalking,
            activityConfidenceHighOrMedium: latestConfidenceOk,
            verticalUserAccelG: latestVerticalAccelG,
            downwardWristDotProduct: latestDownwardDot,
            relativeAltitudeMeters: latestRelativeAltitude
        )
        onMotionSample?(sample)
    }
}
