import Foundation

public struct StandSessionRecord: Codable, Identifiable, Equatable, Sendable {
    public var id: UUID
    public var startedAt: Date
    public var completedAt: Date
    public var plannedSeconds: Int
    public var actualSeconds: Int
    public var trigger: StandTrigger
    public var snoozesUsed: Int

    public init(
        id: UUID = UUID(),
        startedAt: Date,
        completedAt: Date,
        plannedSeconds: Int,
        actualSeconds: Int,
        trigger: StandTrigger,
        snoozesUsed: Int = 0
    ) {
        self.id = id
        self.startedAt = startedAt
        self.completedAt = completedAt
        self.plannedSeconds = max(1, plannedSeconds)
        self.actualSeconds = max(1, actualSeconds)
        self.trigger = trigger
        self.snoozesUsed = max(0, snoozesUsed)
    }

    public var durationLabel: String {
        if actualSeconds >= 60 {
            let mins = max(1, Int(round(Double(actualSeconds) / 60.0)))
            return "\(mins)m"
        }
        return "\(actualSeconds)s"
    }
}

public struct DailyBarBucket: Identifiable, Equatable, Sendable {
    public var id: Date { dayStart }
    public var dayStart: Date
    public var weekdayShort: String
    public var count: Int
    public var standingMinutes: Int

    public init(dayStart: Date, weekdayShort: String, count: Int, standingMinutes: Int) {
        self.dayStart = dayStart
        self.weekdayShort = weekdayShort
        self.count = count
        self.standingMinutes = standingMinutes
    }
}

public struct DailyProgressSummary: Codable, Equatable, Sendable {
    public var todayCount: Int
    public var dailyGoal: Int
    public var currentStreakDays: Int
    public var todayStandingSeconds: Int
    public var recentRecords: [StandSessionRecord]

    public init(
        todayCount: Int = 0,
        dailyGoal: Int = 10,
        currentStreakDays: Int = 0,
        todayStandingSeconds: Int = 0,
        recentRecords: [StandSessionRecord] = []
    ) {
        self.todayCount = todayCount
        self.dailyGoal = max(1, dailyGoal)
        self.currentStreakDays = max(0, currentStreakDays)
        self.todayStandingSeconds = max(0, todayStandingSeconds)
        self.recentRecords = recentRecords
    }

    public var completionFraction: Double {
        min(Double(todayCount) / Double(max(1, dailyGoal)), 1.0)
    }
}
