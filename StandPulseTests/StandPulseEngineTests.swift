import Foundation
import XCTest
@testable import StandPulse

@MainActor
final class StandPulseEngineTests: XCTestCase {
    private var suiteName: String!
    private var userDefaults: UserDefaults!
    private var store: SharedStore!
    private var calendar: Calendar!
    private var mondayMorning: Date!

    override func setUp() {
        super.setUp()
        suiteName = "StandPulseEngineTests.\(UUID().uuidString)"
        userDefaults = UserDefaults(suiteName: suiteName)!
        userDefaults.removePersistentDomain(forName: suiteName)
        store = SharedStore(userDefaults: userDefaults)

        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        calendar = cal

        // Monday, Dec 7, 2026 at 10:00 AM UTC (inside default 9 AM - 6 PM Mon-Fri window)
        var comps = DateComponents()
        comps.year = 2026
        comps.month = 12
        comps.day = 7
        comps.hour = 10
        comps.minute = 0
        comps.second = 0
        mondayMorning = cal.date(from: comps)!
    }

    override func tearDown() {
        userDefaults.removePersistentDomain(forName: suiteName)
        super.tearDown()
    }

    func testFullSittingReminderAutoStandCompleteCycle() {
        var settings = StandPulseSettings.default
        settings.sitIntervalMinutes = 30
        settings.standDurationMinutes = 5
        settings.snoozeDurationMinutes = 5
        settings.autoStartNextSit = true
        store.saveSettings(settings)

        let engine = StandPulseEngine(store: store, calendar: calendar, now: mondayMorning)
        var firedAlerts: [(AlertEvent, AlertMode)] = []
        engine.onPlayAlert = { event, mode in
            firedAlerts.append((event, mode))
        }

        // 1. Start session -> Sitting
        engine.startSession(at: mondayMorning)
        XCTAssertEqual(engine.snapshot.phase, .sitting)
        XCTAssertEqual(engine.remainingSeconds(at: mondayMorning), 30 * 60, accuracy: 0.1)

        // 2. Sitting expires at +30m -> Reminding
        let reminderTime = mondayMorning.addingTimeInterval(30 * 60)
        engine.tick(now: reminderTime)
        XCTAssertEqual(engine.snapshot.phase, .reminding)
        XCTAssertTrue(engine.isDetectingMovement)
        XCTAssertEqual(firedAlerts.last?.0, .standReminder)

        // 3. Auto-detect user standing up via motion sample
        let standTime = reminderTime.addingTimeInterval(4)
        engine.handleMotionSample(
            MotionSample(timestamp: standTime, stepsSinceReminder: 4)
        )
        XCTAssertEqual(engine.snapshot.phase, .standing)
        XCTAssertEqual(engine.snapshot.standTrigger, .autoDetected)
        XCTAssertFalse(engine.isDetectingMovement)
        XCTAssertEqual(engine.remainingSeconds(at: standTime), 5 * 60, accuracy: 0.1)

        // 4. Add +2 min extension during standing
        engine.addStandingMinutes(2, at: standTime.addingTimeInterval(60))
        XCTAssertEqual(engine.remainingSeconds(at: standTime.addingTimeInterval(60)), 6 * 60, accuracy: 0.1)

        // 5. Standing countdown finishes -> logs record, plays alarm, auto-starts next sitting interval
        let completeTime = standTime.addingTimeInterval(7 * 60)
        engine.tick(now: completeTime)
        XCTAssertEqual(firedAlerts.last?.0, .standComplete)
        XCTAssertEqual(engine.history.count, 1)
        XCTAssertEqual(engine.history.first?.trigger, .autoDetected)
        XCTAssertEqual(engine.history.first?.actualSeconds, 7 * 60)
        XCTAssertEqual(engine.dailySummary.todayCount, 1)
        XCTAssertEqual(engine.snapshot.phase, .sitting)
    }

    func testSnoozeNagLimitAndManualStand() {
        var settings = StandPulseSettings.default
        settings.snoozeDurationMinutes = 5
        settings.maxSnoozes = 3
        settings.autoStartNextSit = false
        store.saveSettings(settings)

        let engine = StandPulseEngine(store: store, calendar: calendar, now: mondayMorning)
        engine.startSession(at: mondayMorning)
        engine.triggerReminderNow(at: mondayMorning.addingTimeInterval(10))

        XCTAssertEqual(engine.snapshot.phase, .reminding)
        XCTAssertTrue(engine.canSnooze)

        engine.snooze(at: mondayMorning.addingTimeInterval(12))
        XCTAssertEqual(engine.snapshot.phase, .snoozed)
        XCTAssertEqual(engine.snapshot.snoozeCount, 1)
        XCTAssertEqual(engine.snoozeProgressTitle, "1 of 3")

        engine.snooze(at: mondayMorning.addingTimeInterval(15))
        engine.snooze(at: mondayMorning.addingTimeInterval(18))
        XCTAssertEqual(engine.snapshot.snoozeCount, 3)
        XCTAssertFalse(engine.canSnooze)

        engine.startStanding(trigger: .manual, at: mondayMorning.addingTimeInterval(20))
        XCTAssertEqual(engine.snapshot.phase, .standing)
        XCTAssertEqual(engine.snapshot.standTrigger, .manual)

        engine.completeStandingEarly(at: mondayMorning.addingTimeInterval(80))
        XCTAssertEqual(engine.snapshot.phase, .standingComplete)
        XCTAssertEqual(engine.history.first?.snoozesUsed, 3)
        XCTAssertEqual(engine.history.first?.actualSeconds, 60)

        engine.dismissStandingComplete(at: mondayMorning.addingTimeInterval(85))
        XCTAssertEqual(engine.snapshot.phase, .sitting)
    }

    func testPauseAndResumePreservesRemainingTime() {
        let engine = StandPulseEngine(store: store, calendar: calendar, now: mondayMorning)
        engine.startSession(at: mondayMorning)

        let pauseTime = mondayMorning.addingTimeInterval(10 * 60)
        engine.pause(at: pauseTime)
        XCTAssertEqual(engine.snapshot.phase, .paused)
        XCTAssertEqual(engine.remainingSeconds(at: pauseTime), 35 * 60, accuracy: 0.1)

        // Resume 20 minutes later: remaining time must still be 35 minutes
        let resumeTime = pauseTime.addingTimeInterval(20 * 60)
        engine.resume(at: resumeTime)
        XCTAssertEqual(engine.snapshot.phase, .sitting)
        XCTAssertEqual(engine.remainingSeconds(at: resumeTime), 35 * 60, accuracy: 0.1)
    }

    func testQuietHoursDeferralAndWakeRecovery() {
        // Sunday night at 10:00 PM (outside Mon-Fri 9 AM - 6 PM)
        var comps = DateComponents()
        comps.year = 2026
        comps.month = 12
        comps.day = 6
        comps.hour = 22
        comps.minute = 0
        let sundayNight = calendar.date(from: comps)!

        let engine = StandPulseEngine(store: store, calendar: calendar, now: sundayNight)
        engine.startSession(at: sundayNight)
        XCTAssertEqual(engine.snapshot.phase, .quietHours)

        // Next morning Monday 9:05 AM -> reconcileAfterWake starts sitting automatically
        let monday905 = mondayMorning.addingTimeInterval(-55 * 60)
        engine.reconcileAfterWake(now: monday905)
        XCTAssertEqual(engine.snapshot.phase, .sitting)
    }

    func testPersistenceRoundTrip() {
        var settings = StandPulseSettings.default
        settings.sitIntervalMinutes = 50
        settings.alertMode = .both
        store.saveSettings(settings)

        let rec = StandSessionRecord(
            startedAt: mondayMorning.addingTimeInterval(-300),
            completedAt: mondayMorning,
            plannedSeconds: 300,
            actualSeconds: 300,
            trigger: .autoDetected,
            snoozesUsed: 1
        )
        store.saveRecords([rec], now: mondayMorning, calendar: calendar)

        let reloadedSettings = store.loadSettings()
        let reloadedRecords = store.loadRecords()
        XCTAssertEqual(reloadedSettings, settings)
        XCTAssertEqual(reloadedRecords, [rec])
    }
}
