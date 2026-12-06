import Combine
import Foundation

@MainActor
public final class StandPulseEngine: ObservableObject {
    @Published public private(set) var settings: StandPulseSettings
    @Published public private(set) var snapshot: TimerSnapshot
    @Published public private(set) var history: [StandSessionRecord]
    @Published public private(set) var dailySummary: DailyProgressSummary
    @Published public private(set) var now: Date
    @Published public private(set) var isDetectingMovement: Bool = false
    @Published public private(set) var lastCompletedBanner: StandSessionRecord?

    public var onPlayAlert: ((AlertEvent, AlertMode) -> Void)?
    public var onScheduleNotifications: ((TimerSnapshot, StandPulseSettings) -> Void)?
    public var onDetectionActiveChanged: ((Bool) -> Void)?
    public var onStateChanged: ((TimerSnapshot, StandPulseSettings, [StandSessionRecord]) -> Void)?

    private let store: SharedStore
    private let calendar: Calendar
    private let classifier = StandDetectionClassifier()

    public init(
        store: SharedStore = SharedStore(),
        calendar: Calendar = .current,
        now: Date = Date()
    ) {
        self.store = store
        self.calendar = calendar
        self.now = now

        let loadedSettings = store.loadSettings()
        let loadedHistory = store.loadRecords()
        let loadedSnapshot = store.loadSnapshot(defaultSettings: loadedSettings)

        self.settings = loadedSettings
        self.history = loadedHistory
        self.snapshot = loadedSnapshot
        self.dailySummary = StreakCalculator.makeSummary(
            records: loadedHistory,
            dailyGoal: loadedSettings.dailyStandGoal,
            now: now,
            calendar: calendar
        )
        self.isDetectingMovement = loadedSnapshot.phase.isDetectionActive && loadedSettings.autoDetectStandUp
    }

    // MARK: - Computed Helpers

    public var canSnooze: Bool {
        settings.maxSnoozes == 0 || snapshot.snoozeCount < settings.maxSnoozes
    }

    public var snoozeProgressTitle: String {
        if settings.maxSnoozes == 0 {
            return "Snooze \(snapshot.snoozeCount)"
        }
        return "\(max(1, snapshot.snoozeCount)) of \(settings.maxSnoozes)"
    }

    public var weeklyBuckets: [DailyBarBucket] {
        StreakCalculator.weeklyBuckets(records: history, now: now, calendar: calendar)
    }

    public func remainingSeconds(at date: Date? = nil) -> TimeInterval {
        snapshot.remainingSeconds(at: date ?? now)
    }

    public func progress(at date: Date? = nil) -> Double {
        snapshot.progress(at: date ?? now)
    }

    // MARK: - Session Lifecycle Commands

    public func startSession(at date: Date = Date()) {
        now = date
        lastCompletedBanner = nil
        classifier.reset()

        if !ActiveHoursSchedule.isWithinActiveHours(date, settings: settings, calendar: calendar) {
            enterQuietHours(previousPhase: .sitting, remainingWhenPaused: settings.sitIntervalSeconds, at: date)
        } else {
            enterSitting(at: date, snoozeCount: 0)
        }
        persistAndNotify(scheduleNotifications: true)
    }

    public func resetToIdle(at date: Date = Date()) {
        now = date
        lastCompletedBanner = nil
        classifier.reset()
        snapshot = TimerSnapshot.initial(settings: settings, now: date)
        persistAndNotify(scheduleNotifications: true)
    }

    public func pause(at date: Date = Date()) {
        now = date
        guard snapshot.phase == .sitting ||
              snapshot.phase == .reminding ||
              snapshot.phase == .snoozed ||
              snapshot.phase == .standing else {
            return
        }

        let remaining = snapshot.remainingSeconds(at: date)
        let currentPhase = snapshot.phase
        snapshot.previousActivePhase = currentPhase
        snapshot.remainingSecondsWhenPaused = remaining
        snapshot.phase = .paused
        snapshot.phaseEndDate = nil
        snapshot.lastUpdated = date
        classifier.reset()

        persistAndNotify(scheduleNotifications: true)
    }

    public func resume(at date: Date = Date()) {
        now = date
        if snapshot.phase == .idle {
            startSession(at: date)
            return
        }

        guard snapshot.phase == .paused || snapshot.phase == .quietHours else {
            return
        }

        if !ActiveHoursSchedule.isWithinActiveHours(date, settings: settings, calendar: calendar) {
            enterQuietHours(
                previousPhase: snapshot.previousActivePhase ?? .sitting,
                remainingWhenPaused: snapshot.remainingSecondsWhenPaused ?? settings.sitIntervalSeconds,
                at: date
            )
            persistAndNotify(scheduleNotifications: true)
            return
        }

        let target = snapshot.previousActivePhase ?? .sitting
        let remaining = snapshot.remainingSecondsWhenPaused ?? settings.sitIntervalSeconds

        switch target {
        case .sitting:
            let duration = max(1, remaining)
            snapshot.phase = .sitting
            snapshot.previousActivePhase = nil
            snapshot.phaseStartDate = date
            snapshot.phaseEndDate = date.addingTimeInterval(duration)
            snapshot.remainingSecondsWhenPaused = nil
            snapshot.lastUpdated = date
        case .reminding:
            classifier.reset()
            snapshot.phase = .reminding
            snapshot.previousActivePhase = nil
            snapshot.phaseStartDate = date
            snapshot.phaseEndDate = remaining > 0 ? date.addingTimeInterval(remaining) : nil
            snapshot.remainingSecondsWhenPaused = nil
            snapshot.lastUpdated = date
        case .snoozed:
            classifier.reset()
            let duration = max(1, remaining)
            snapshot.phase = .snoozed
            snapshot.previousActivePhase = nil
            snapshot.phaseStartDate = date
            snapshot.phaseEndDate = date.addingTimeInterval(duration)
            snapshot.remainingSecondsWhenPaused = nil
            snapshot.lastUpdated = date
        case .standing:
            let duration = max(1, remaining)
            snapshot.phase = .standing
            snapshot.previousActivePhase = nil
            snapshot.phaseStartDate = date
            snapshot.phaseEndDate = date.addingTimeInterval(duration)
            snapshot.remainingSecondsWhenPaused = nil
            snapshot.lastUpdated = date
        default:
            enterSitting(at: date, snoozeCount: 0)
        }

        persistAndNotify(scheduleNotifications: true)
    }

    public func triggerReminderNow(at date: Date = Date()) {
        now = date
        lastCompletedBanner = nil
        enterReminding(at: date, snoozeCount: 0)
        onPlayAlert?(.standReminder, settings.alertMode)
        persistAndNotify(scheduleNotifications: true)
    }

    public func snooze(at date: Date = Date()) {
        now = date
        guard snapshot.phase == .reminding || snapshot.phase == .snoozed else { return }
        guard canSnooze else { return }

        enterSnoozed(at: date, snoozeCount: snapshot.snoozeCount + 1)
        persistAndNotify(scheduleNotifications: true)
    }

    public func startStanding(trigger: StandTrigger = .manual, at date: Date = Date()) {
        now = date
        lastCompletedBanner = nil
        classifier.reset()

        let duration = settings.standDurationSeconds
        snapshot = TimerSnapshot(
            phase: .standing,
            previousActivePhase: nil,
            phaseStartDate: date,
            phaseEndDate: date.addingTimeInterval(duration),
            remainingSecondsWhenPaused: nil,
            totalDurationSeconds: duration,
            snoozeCount: snapshot.snoozeCount,
            standTrigger: trigger,
            lastUpdated: date
        )
        persistAndNotify(scheduleNotifications: true)
    }

    public func addStandingMinutes(_ minutes: Int = 2, at date: Date = Date()) {
        now = date
        guard snapshot.phase == .standing, let currentEnd = snapshot.phaseEndDate else { return }
        let addedSeconds: TimeInterval = settings.quickTestMode
            ? TimeInterval(max(5, minutes * 5))
            : TimeInterval(max(1, minutes) * 60)

        snapshot.phaseEndDate = currentEnd.addingTimeInterval(addedSeconds)
        snapshot.totalDurationSeconds += addedSeconds
        snapshot.lastUpdated = date
        persistAndNotify(scheduleNotifications: true)
    }

    public func completeStandingEarly(at date: Date = Date()) {
        now = date
        guard snapshot.phase == .standing else { return }
        let started = snapshot.phaseStartDate ?? date
        let elapsed = max(1, Int(round(date.timeIntervalSince(started))))
        finishStanding(completedAt: date, actualSeconds: elapsed, fireAlarm: false)
        persistAndNotify(scheduleNotifications: true)
    }

    public func dismissStandingComplete(at date: Date = Date()) {
        now = date
        guard snapshot.phase == .standingComplete else { return }
        if !ActiveHoursSchedule.isWithinActiveHours(date, settings: settings, calendar: calendar) {
            enterQuietHours(previousPhase: .sitting, remainingWhenPaused: settings.sitIntervalSeconds, at: date)
        } else {
            enterSitting(at: date, snoozeCount: 0)
        }
        persistAndNotify(scheduleNotifications: true)
    }

    public func dismissBanner() {
        lastCompletedBanner = nil
    }

    // MARK: - Motion Detection

    public func handleMotionSample(_ sample: MotionSample) {
        guard settings.autoDetectStandUp else { return }
        guard snapshot.phase.isDetectionActive else { return }

        if classifier.evaluate(sample: sample, sensitivity: settings.detectionSensitivity) {
            startStanding(trigger: .autoDetected, at: sample.timestamp)
        }
    }

    public func simulateStandUpDetection(at date: Date = Date()) {
        now = date
        guard snapshot.phase.isDetectionActive else { return }
        startStanding(trigger: .autoDetected, at: date)
    }

    // MARK: - Periodic Tick & Wake Reconciliation

    public func tick(now currentDate: Date = Date()) {
        reconcileAfterWake(now: currentDate)
    }

    public func reconcileAfterWake(now currentDate: Date = Date()) {
        self.now = currentDate
        var mutated = false
        var pendingAlert: AlertEvent?

        // Check active-hours transition for active sitting/reminding/snoozed states
        if (snapshot.phase == .sitting || snapshot.phase == .reminding || snapshot.phase == .snoozed) &&
           !ActiveHoursSchedule.isWithinActiveHours(currentDate, settings: settings, calendar: calendar) {
            enterQuietHours(
                previousPhase: .sitting,
                remainingWhenPaused: settings.sitIntervalSeconds,
                at: currentDate
            )
            persistAndNotify(scheduleNotifications: true)
            return
        }

        // Advance sequentially across any missed phase deadlines
        for _ in 0..<24 {
            switch snapshot.phase {
            case .quietHours:
                if ActiveHoursSchedule.isWithinActiveHours(currentDate, settings: settings, calendar: calendar) {
                    let resumeStart = snapshot.phaseEndDate ?? currentDate
                    let effectiveStart = min(resumeStart, currentDate)
                    enterSitting(at: effectiveStart, snoozeCount: 0)
                    mutated = true
                } else {
                    if let end = snapshot.phaseEndDate, end <= currentDate {
                        snapshot.phaseEndDate = ActiveHoursSchedule.nextActiveWindowStart(
                            after: currentDate,
                            settings: settings,
                            calendar: calendar
                        )
                        mutated = true
                    }
                    break
                }

            case .sitting:
                guard let end = snapshot.phaseEndDate, end <= currentDate else {
                    break
                }
                if !ActiveHoursSchedule.isWithinActiveHours(end, settings: settings, calendar: calendar) {
                    enterQuietHours(previousPhase: .sitting, remainingWhenPaused: settings.sitIntervalSeconds, at: end)
                    mutated = true
                } else {
                    enterReminding(at: end, snoozeCount: 0)
                    pendingAlert = .standReminder
                    mutated = true
                }

            case .reminding:
                guard let end = snapshot.phaseEndDate, end <= currentDate else {
                    break
                }
                if canSnooze {
                    enterSnoozed(at: end, snoozeCount: snapshot.snoozeCount + 1)
                    pendingAlert = .snoozeReminder
                    mutated = true
                } else {
                    // Max snoozes exhausted: remain in reminding without auto-snooze loop
                    snapshot.phaseEndDate = nil
                    snapshot.totalDurationSeconds = 0
                    snapshot.lastUpdated = currentDate
                    mutated = true
                }

            case .snoozed:
                guard let end = snapshot.phaseEndDate, end <= currentDate else {
                    break
                }
                if canSnooze {
                    enterSnoozed(at: end, snoozeCount: snapshot.snoozeCount + 1)
                    pendingAlert = .snoozeReminder
                    mutated = true
                } else {
                    enterReminding(at: end, snoozeCount: snapshot.snoozeCount)
                    snapshot.phaseEndDate = nil
                    snapshot.totalDurationSeconds = 0
                    pendingAlert = .standReminder
                    mutated = true
                }

            case .standing:
                guard let end = snapshot.phaseEndDate, end <= currentDate else {
                    break
                }
                let actual = max(1, Int(round(snapshot.totalDurationSeconds)))
                finishStanding(completedAt: end, actualSeconds: actual, fireAlarm: true)
                pendingAlert = .standComplete
                mutated = true

            case .idle, .paused, .standingComplete:
                break
            }

            // Stop looping if the current phase is no longer expired
            if let nextEnd = snapshot.phaseEndDate {
                if nextEnd > currentDate {
                    break
                }
            } else if snapshot.phase != .quietHours {
                break
            } else if !ActiveHoursSchedule.isWithinActiveHours(currentDate, settings: settings, calendar: calendar) {
                break
            }
        }

        if let alert = pendingAlert {
            onPlayAlert?(alert, settings.alertMode)
        }

        if mutated {
            persistAndNotify(scheduleNotifications: true)
        }
    }

    // MARK: - Settings & Sync

    public func updateSettings(_ newSettings: StandPulseSettings, at date: Date = Date()) {
        now = date
        let oldSettings = settings
        settings = newSettings
        store.saveSettings(newSettings)

        // Update standing goal summary immediately
        dailySummary = StreakCalculator.makeSummary(
            records: history,
            dailyGoal: newSettings.dailyStandGoal,
            now: date,
            calendar: calendar
        )

        var scheduleChanged = false

        if snapshot.phase == .idle {
            snapshot.totalDurationSeconds = newSettings.sitIntervalSeconds
            snapshot.lastUpdated = date
            scheduleChanged = true
        } else if snapshot.phase == .sitting,
                  oldSettings.sitIntervalSeconds != newSettings.sitIntervalSeconds,
                  let start = snapshot.phaseStartDate {
            let newTotal = newSettings.sitIntervalSeconds
            let newEnd = max(date.addingTimeInterval(1), start.addingTimeInterval(newTotal))
            snapshot.totalDurationSeconds = newTotal
            snapshot.phaseEndDate = newEnd
            snapshot.lastUpdated = date
            scheduleChanged = true
        } else if snapshot.phase == .standing,
                  oldSettings.standDurationSeconds != newSettings.standDurationSeconds,
                  let start = snapshot.phaseStartDate {
            let newTotal = newSettings.standDurationSeconds
            let newEnd = max(date.addingTimeInterval(1), start.addingTimeInterval(newTotal))
            snapshot.totalDurationSeconds = newTotal
            snapshot.phaseEndDate = newEnd
            snapshot.lastUpdated = date
            scheduleChanged = true
        }

        if newSettings.activeHoursEnabled &&
           (snapshot.phase == .sitting || snapshot.phase == .reminding || snapshot.phase == .snoozed) &&
           !ActiveHoursSchedule.isWithinActiveHours(date, settings: newSettings, calendar: calendar) {
            enterQuietHours(previousPhase: .sitting, remainingWhenPaused: newSettings.sitIntervalSeconds, at: date)
            scheduleChanged = true
        } else if snapshot.phase == .quietHours &&
                  (!newSettings.activeHoursEnabled ||
                   ActiveHoursSchedule.isWithinActiveHours(date, settings: newSettings, calendar: calendar)) {
            enterSitting(at: date, snoozeCount: 0)
            scheduleChanged = true
        } else if snapshot.phase == .quietHours {
            snapshot.phaseEndDate = ActiveHoursSchedule.nextActiveWindowStart(
                after: date,
                settings: newSettings,
                calendar: calendar
            )
            scheduleChanged = true
        }

        persistAndNotify(scheduleNotifications: scheduleChanged)
    }

    public func applyRemoteCommand(_ command: RemoteCommand, at date: Date = Date()) {
        switch command {
        case .startSession:
            startSession(at: date)
        case .pause:
            pause(at: date)
        case .resume:
            resume(at: date)
        case .startStanding:
            startStanding(trigger: .manual, at: date)
        case .snooze:
            snooze(at: date)
        case .addTwoMinutes:
            addStandingMinutes(2, at: date)
        case .doneEarly:
            completeStandingEarly(at: date)
        case .dismissComplete:
            dismissStandingComplete(at: date)
        case .simulateStandUp:
            simulateStandUpDetection(at: date)
        case .resetSession:
            resetToIdle(at: date)
        }
    }

    public func applySyncedState(
        settings incomingSettings: StandPulseSettings?,
        snapshot incomingSnapshot: TimerSnapshot?,
        records incomingRecords: [StandSessionRecord]?
    ) {
        if let incomingSettings {
            self.settings = incomingSettings
            store.saveSettings(incomingSettings)
        }

        if let incomingRecords {
            let merged = mergeRecords(existing: self.history, incoming: incomingRecords)
            self.history = merged
            store.saveRecords(merged, now: now, calendar: calendar)
        }

        if let incomingSnapshot, incomingSnapshot.lastUpdated >= self.snapshot.lastUpdated {
            self.snapshot = incomingSnapshot
            store.saveSnapshot(incomingSnapshot)
        }

        self.dailySummary = StreakCalculator.makeSummary(
            records: self.history,
            dailyGoal: self.settings.dailyStandGoal,
            now: now,
            calendar: calendar
        )

        updateDetectionState()
    }

    public func makeSyncEnvelope() -> SyncEnvelope {
        SyncEnvelope(
            settings: settings,
            snapshot: snapshot,
            records: Array(history.prefix(60)),
            command: nil,
            sentAt: now
        )
    }

    // MARK: - Private Transition Helpers

    private func enterSitting(at date: Date, snoozeCount: Int) {
        classifier.reset()
        let duration = settings.sitIntervalSeconds
        snapshot = TimerSnapshot(
            phase: .sitting,
            previousActivePhase: nil,
            phaseStartDate: date,
            phaseEndDate: date.addingTimeInterval(duration),
            remainingSecondsWhenPaused: nil,
            totalDurationSeconds: duration,
            snoozeCount: snoozeCount,
            standTrigger: nil,
            lastUpdated: date
        )
    }

    private func enterReminding(at date: Date, snoozeCount: Int) {
        classifier.reset()
        let grace = settings.effectiveAutoSnoozeSeconds
        let canAutoSnooze = grace > 0 && (settings.maxSnoozes == 0 || snoozeCount < settings.maxSnoozes)
        snapshot = TimerSnapshot(
            phase: .reminding,
            previousActivePhase: nil,
            phaseStartDate: date,
            phaseEndDate: canAutoSnooze ? date.addingTimeInterval(grace) : nil,
            remainingSecondsWhenPaused: nil,
            totalDurationSeconds: canAutoSnooze ? grace : 0,
            snoozeCount: snoozeCount,
            standTrigger: nil,
            lastUpdated: date
        )
    }

    private func enterSnoozed(at date: Date, snoozeCount: Int) {
        classifier.reset()
        let duration = settings.snoozeDurationSeconds
        snapshot = TimerSnapshot(
            phase: .snoozed,
            previousActivePhase: nil,
            phaseStartDate: date,
            phaseEndDate: date.addingTimeInterval(duration),
            remainingSecondsWhenPaused: nil,
            totalDurationSeconds: duration,
            snoozeCount: snoozeCount,
            standTrigger: nil,
            lastUpdated: date
        )
    }

    private func enterQuietHours(
        previousPhase: TimerPhase,
        remainingWhenPaused: TimeInterval,
        at date: Date
    ) {
        classifier.reset()
        let nextStart = ActiveHoursSchedule.nextActiveWindowStart(
            after: date,
            settings: settings,
            calendar: calendar
        )
        snapshot = TimerSnapshot(
            phase: .quietHours,
            previousActivePhase: previousPhase,
            phaseStartDate: date,
            phaseEndDate: nextStart,
            remainingSecondsWhenPaused: remainingWhenPaused,
            totalDurationSeconds: settings.sitIntervalSeconds,
            snoozeCount: 0,
            standTrigger: nil,
            lastUpdated: date
        )
    }

    private func finishStanding(completedAt date: Date, actualSeconds: Int, fireAlarm: Bool) {
        classifier.reset()
        let record = StandSessionRecord(
            startedAt: snapshot.phaseStartDate ?? date.addingTimeInterval(-TimeInterval(actualSeconds)),
            completedAt: date,
            plannedSeconds: max(1, Int(round(snapshot.totalDurationSeconds))),
            actualSeconds: max(1, actualSeconds),
            trigger: snapshot.standTrigger ?? .manual,
            snoozesUsed: snapshot.snoozeCount
        )

        history.insert(record, at: 0)
        store.saveRecords(history, now: date, calendar: calendar)
        history = store.loadRecords()
        lastCompletedBanner = record

        dailySummary = StreakCalculator.makeSummary(
            records: history,
            dailyGoal: settings.dailyStandGoal,
            now: date,
            calendar: calendar
        )

        if fireAlarm {
            onPlayAlert?(.standComplete, settings.alertMode)
        }

        if settings.autoStartNextSit {
            if !ActiveHoursSchedule.isWithinActiveHours(date, settings: settings, calendar: calendar) {
                enterQuietHours(previousPhase: .sitting, remainingWhenPaused: settings.sitIntervalSeconds, at: date)
            } else {
                enterSitting(at: date, snoozeCount: 0)
            }
        } else {
            snapshot = TimerSnapshot(
                phase: .standingComplete,
                previousActivePhase: nil,
                phaseStartDate: date,
                phaseEndDate: nil,
                remainingSecondsWhenPaused: nil,
                totalDurationSeconds: snapshot.totalDurationSeconds,
                snoozeCount: snapshot.snoozeCount,
                standTrigger: snapshot.standTrigger,
                lastUpdated: date
            )
        }
    }

    private func persistAndNotify(scheduleNotifications: Bool) {
        store.saveSettings(settings)
        store.saveSnapshot(snapshot)
        updateDetectionState()

        if scheduleNotifications {
            onScheduleNotifications?(snapshot, settings)
        }
        onStateChanged?(snapshot, settings, Array(history.prefix(60)))
    }

    private func updateDetectionState() {
        let shouldDetect = snapshot.phase.isDetectionActive && settings.autoDetectStandUp
        if isDetectingMovement != shouldDetect {
            isDetectingMovement = shouldDetect
            onDetectionActiveChanged?(shouldDetect)
        } else {
            onDetectionActiveChanged?(shouldDetect)
        }
    }

    private func mergeRecords(
        existing: [StandSessionRecord],
        incoming: [StandSessionRecord]
    ) -> [StandSessionRecord] {
        var byId: [UUID: StandSessionRecord] = [:]
        for rec in existing {
            byId[rec.id] = rec
        }
        for rec in incoming {
            byId[rec.id] = rec
        }
        return byId.values.sorted { $0.completedAt > $1.completedAt }
    }
}
