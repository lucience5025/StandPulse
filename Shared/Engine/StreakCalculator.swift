import Foundation

public enum StreakCalculator {
    public static func makeSummary(
        records: [StandSessionRecord],
        dailyGoal: Int,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> DailyProgressSummary {
        let todayStart = calendar.startOfDay(for: now)
        let todayRecords = records
            .filter { calendar.isDate($0.completedAt, inSameDayAs: now) }
            .sorted { $0.completedAt > $1.completedAt }

        let todayStandingSeconds = todayRecords.reduce(0) { $0 + $1.actualSeconds }
        let streak = computeStreakDays(records: records, todayStart: todayStart, calendar: calendar)
        let sortedRecent = records.sorted { $0.completedAt > $1.completedAt }

        return DailyProgressSummary(
            todayCount: todayRecords.count,
            dailyGoal: dailyGoal,
            currentStreakDays: streak,
            todayStandingSeconds: todayStandingSeconds,
            recentRecords: Array(sortedRecent.prefix(30))
        )
    }

    public static func computeStreakDays(
        records: [StandSessionRecord],
        todayStart: Date,
        calendar: Calendar = .current
    ) -> Int {
        guard !records.isEmpty else { return 0 }

        let activeDays: Set<Date> = Set(records.map { calendar.startOfDay(for: $0.completedAt) })
        var cursorDay = todayStart

        // If the user hasn't completed a stand today yet, preserve yesterday's active streak.
        if !activeDays.contains(cursorDay) {
            guard let yesterday = calendar.date(byAdding: .day, value: -1, to: todayStart),
                  activeDays.contains(yesterday) else {
                return 0
            }
            cursorDay = yesterday
        }

        var streak = 0
        while activeDays.contains(cursorDay) {
            streak += 1
            guard let prev = calendar.date(byAdding: .day, value: -1, to: cursorDay) else {
                break
            }
            cursorDay = prev
        }
        return streak
    }

    public static func weeklyBuckets(
        records: [StandSessionRecord],
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> [DailyBarBucket] {
        let todayStart = calendar.startOfDay(for: now)
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.dateFormat = "EEE"

        var buckets: [DailyBarBucket] = []
        for offset in stride(from: -6, through: 0, by: 1) {
            guard let day = calendar.date(byAdding: .day, value: offset, to: todayStart) else {
                continue
            }
            let dayRecords = records.filter { calendar.isDate($0.completedAt, inSameDayAs: day) }
            let minutes = Int(round(Double(dayRecords.reduce(0) { $0 + $1.actualSeconds }) / 60.0))
            buckets.append(
                DailyBarBucket(
                    dayStart: day,
                    weekdayShort: formatter.string(from: day),
                    count: dayRecords.count,
                    standingMinutes: minutes
                )
            )
        }
        return buckets
    }
}
