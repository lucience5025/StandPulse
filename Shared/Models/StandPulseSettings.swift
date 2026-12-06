import Foundation

public struct StandPulseSettings: Codable, Equatable, Sendable {
    public var sitIntervalMinutes: Int
    public var standDurationMinutes: Int
    public var snoozeDurationMinutes: Int
    public var maxSnoozes: Int
    public var autoSnoozeAfterSeconds: Int
    public var alertMode: AlertMode
    public var activeHoursEnabled: Bool
    public var activeStartHour: Int
    public var activeStartMinute: Int
    public var activeEndHour: Int
    public var activeEndMinute: Int
    public var activeWeekdays: Set<Int>
    public var autoDetectStandUp: Bool
    public var detectionSensitivity: DetectionSensitivity
    public var autoStartNextSit: Bool
    public var dailyStandGoal: Int
    public var quickTestMode: Bool

    public init(
        sitIntervalMinutes: Int = 45,
        standDurationMinutes: Int = 5,
        snoozeDurationMinutes: Int = 5,
        maxSnoozes: Int = 3,
        autoSnoozeAfterSeconds: Int = 60,
        alertMode: AlertMode = .vibration,
        activeHoursEnabled: Bool = true,
        activeStartHour: Int = 9,
        activeStartMinute: Int = 0,
        activeEndHour: Int = 18,
        activeEndMinute: Int = 0,
        activeWeekdays: Set<Int> = [2, 3, 4, 5, 6],
        autoDetectStandUp: Bool = true,
        detectionSensitivity: DetectionSensitivity = .hybrid,
        autoStartNextSit: Bool = true,
        dailyStandGoal: Int = 10,
        quickTestMode: Bool = false
    ) {
        self.sitIntervalMinutes = min(max(sitIntervalMinutes, 5), 120)
        self.standDurationMinutes = min(max(standDurationMinutes, 1), 30)
        self.snoozeDurationMinutes = min(max(snoozeDurationMinutes, 1), 15)
        self.maxSnoozes = min(max(maxSnoozes, 0), 5)
        self.autoSnoozeAfterSeconds = min(max(autoSnoozeAfterSeconds, 0), 300)
        self.alertMode = alertMode
        self.activeHoursEnabled = activeHoursEnabled
        self.activeStartHour = min(max(activeStartHour, 0), 23)
        self.activeStartMinute = min(max(activeStartMinute, 0), 59)
        self.activeEndHour = min(max(activeEndHour, 0), 23)
        self.activeEndMinute = min(max(activeEndMinute, 0), 59)
        self.activeWeekdays = activeWeekdays.isEmpty ? [2, 3, 4, 5, 6] : activeWeekdays
        self.autoDetectStandUp = autoDetectStandUp
        self.detectionSensitivity = detectionSensitivity
        self.autoStartNextSit = autoStartNextSit
        self.dailyStandGoal = min(max(dailyStandGoal, 1), 24)
        self.quickTestMode = quickTestMode
    }

    public static let `default` = StandPulseSettings()

    /// Effective sitting interval in seconds. When quickTestMode is enabled, uses seconds for rapid testing.
    public var sitIntervalSeconds: TimeInterval {
        quickTestMode ? TimeInterval(max(10, min(sitIntervalMinutes, 60))) : TimeInterval(sitIntervalMinutes * 60)
    }

    /// Effective standing duration in seconds. When quickTestMode is enabled, uses seconds for rapid testing.
    public var standDurationSeconds: TimeInterval {
        quickTestMode ? TimeInterval(max(5, min(standDurationMinutes * 2, 30))) : TimeInterval(standDurationMinutes * 60)
    }

    /// Effective snooze duration in seconds. When quickTestMode is enabled, uses seconds for rapid testing.
    public var snoozeDurationSeconds: TimeInterval {
        quickTestMode ? TimeInterval(max(5, min(snoozeDurationMinutes * 2, 20))) : TimeInterval(snoozeDurationMinutes * 60)
    }

    /// Effective auto-snooze grace period after reminder fires when user does not respond.
    public var effectiveAutoSnoozeSeconds: TimeInterval {
        guard autoSnoozeAfterSeconds > 0 else { return 0 }
        return quickTestMode ? 8 : TimeInterval(autoSnoozeAfterSeconds)
    }

    public var activeHoursFormatted: String {
        guard activeHoursEnabled else { return "Always on" }
        return "\(Self.formatHourMinute(hour: activeStartHour, minute: activeStartMinute))–\(Self.formatHourMinute(hour: activeEndHour, minute: activeEndMinute))"
    }

    public var sitIntervalFormatted: String {
        quickTestMode ? "\(Int(sitIntervalSeconds)) sec" : "\(sitIntervalMinutes) min"
    }

    public var standDurationFormatted: String {
        quickTestMode ? "\(Int(standDurationSeconds)) sec" : "\(standDurationMinutes) min"
    }

    public var snoozeDurationFormatted: String {
        quickTestMode ? "\(Int(snoozeDurationSeconds)) sec" : "\(snoozeDurationMinutes) min"
    }

    public static func formatHourMinute(hour: Int, minute: Int) -> String {
        let h12 = hour % 12 == 0 ? 12 : hour % 12
        let period = hour < 12 ? "AM" : "PM"
        if minute == 0 {
            return "\(h12) \(period)"
        }
        return String(format: "%d:%02d %@", h12, minute, period)
    }
}
