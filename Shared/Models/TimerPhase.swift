import Foundation

public enum StandTrigger: String, Codable, Equatable, Sendable {
    case autoDetected
    case manual

    public var badgeText: String {
        switch self {
        case .autoDetected: return "Auto-detected"
        case .manual: return "Started manually"
        }
    }
}

public enum TimerPhase: String, Codable, Equatable, Sendable {
    case idle
    case sitting
    case reminding
    case snoozed
    case standing
    case standingComplete
    case paused
    case quietHours

    public var isCountableTimer: Bool {
        switch self {
        case .sitting, .reminding, .snoozed, .standing:
            return true
        case .idle, .standingComplete, .paused, .quietHours:
            return false
        }
    }

    public var isDetectionActive: Bool {
        self == .reminding || self == .snoozed
    }
}

public enum AlertEvent: String, Codable, Equatable, Sendable {
    case standReminder
    case snoozeReminder
    case standComplete
}

public struct TimerSnapshot: Codable, Equatable, Sendable {
    public var phase: TimerPhase
    public var previousActivePhase: TimerPhase?
    public var phaseStartDate: Date?
    public var phaseEndDate: Date?
    public var remainingSecondsWhenPaused: TimeInterval?
    public var totalDurationSeconds: TimeInterval
    public var snoozeCount: Int
    public var standTrigger: StandTrigger?
    public var lastUpdated: Date

    public init(
        phase: TimerPhase = .idle,
        previousActivePhase: TimerPhase? = nil,
        phaseStartDate: Date? = nil,
        phaseEndDate: Date? = nil,
        remainingSecondsWhenPaused: TimeInterval? = nil,
        totalDurationSeconds: TimeInterval = 45 * 60,
        snoozeCount: Int = 0,
        standTrigger: StandTrigger? = nil,
        lastUpdated: Date = Date()
    ) {
        self.phase = phase
        self.previousActivePhase = previousActivePhase
        self.phaseStartDate = phaseStartDate
        self.phaseEndDate = phaseEndDate
        self.remainingSecondsWhenPaused = remainingSecondsWhenPaused
        self.totalDurationSeconds = totalDurationSeconds
        self.snoozeCount = snoozeCount
        self.standTrigger = standTrigger
        self.lastUpdated = lastUpdated
    }

    public func remainingSeconds(at now: Date) -> TimeInterval {
        switch phase {
        case .paused:
            return max(0, remainingSecondsWhenPaused ?? 0)
        case .idle:
            return totalDurationSeconds
        case .quietHours:
            if let end = phaseEndDate {
                return max(0, end.timeIntervalSince(now))
            }
            return 0
        case .standingComplete:
            return 0
        case .sitting, .reminding, .snoozed, .standing:
            guard let end = phaseEndDate else { return 0 }
            return max(0, end.timeIntervalSince(now))
        }
    }

    public func progress(at now: Date) -> Double {
        guard totalDurationSeconds > 0 else { return 0 }
        let remaining = remainingSeconds(at: now)
        let elapsed = totalDurationSeconds - remaining
        return min(max(elapsed / totalDurationSeconds, 0), 1)
    }

    public static func initial(settings: StandPulseSettings, now: Date = Date()) -> TimerSnapshot {
        TimerSnapshot(
            phase: .idle,
            previousActivePhase: nil,
            phaseStartDate: nil,
            phaseEndDate: nil,
            remainingSecondsWhenPaused: nil,
            totalDurationSeconds: settings.sitIntervalSeconds,
            snoozeCount: 0,
            standTrigger: nil,
            lastUpdated: now
        )
    }
}
