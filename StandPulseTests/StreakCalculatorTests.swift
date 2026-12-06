import Foundation
import XCTest
@testable import StandPulse

final class StreakCalculatorTests: XCTestCase {
    private var calendar: Calendar!
    private var today: Date!

    override func setUp() {
        super.setUp()
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        calendar = cal

        var comps = DateComponents()
        comps.year = 2026
        comps.month = 12
        comps.day = 7
        comps.hour = 14
        today = cal.date(from: comps)!
    }

    private func record(daysAgo: Int, durationSec: Int = 300) -> StandSessionRecord {
        let completed = calendar.date(byAdding: .day, value: -daysAgo, to: today)!
        return StandSessionRecord(
            startedAt: completed.addingTimeInterval(-TimeInterval(durationSec)),
            completedAt: completed,
            plannedSeconds: durationSec,
            actualSeconds: durationSec,
            trigger: .autoDetected
        )
    }

    func testConsecutiveMultiDayStreak() {
        let records = [
            record(daysAgo: 0),
            record(daysAgo: 0),
            record(daysAgo: 1),
            record(daysAgo: 2),
            record(daysAgo: 3),
            record(daysAgo: 5) // Gap at day 4 breaks earlier chain
        ]

        let summary = StreakCalculator.makeSummary(
            records: records,
            dailyGoal: 10,
            now: today,
            calendar: calendar
        )

        XCTAssertEqual(summary.todayCount, 2)
        XCTAssertEqual(summary.currentStreakDays, 4)
        XCTAssertEqual(summary.todayStandingSeconds, 600)
    }

    func testStreakPreservedBeforeFirstStandToday() {
        let records = [
            record(daysAgo: 1),
            record(daysAgo: 2)
        ]

        let summary = StreakCalculator.makeSummary(
            records: records,
            dailyGoal: 10,
            now: today,
            calendar: calendar
        )

        XCTAssertEqual(summary.todayCount, 0)
        XCTAssertEqual(summary.currentStreakDays, 2)
    }

    func testWeeklyBucketsReturnsSevenDays() {
        let records = [record(daysAgo: 0), record(daysAgo: 6)]
        let buckets = StreakCalculator.weeklyBuckets(records: records, now: today, calendar: calendar)
        XCTAssertEqual(buckets.count, 7)
        XCTAssertEqual(buckets.first?.count, 1)
        XCTAssertEqual(buckets.last?.count, 1)
    }
}
