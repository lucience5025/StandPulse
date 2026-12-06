import Foundation
import WidgetKit

public struct StandPulseWidgetEntry: TimelineEntry {
    public let date: Date
    public let snapshot: TimerSnapshot
    public let settings: StandPulseSettings
    public let summary: DailyProgressSummary

    public init(
        date: Date,
        snapshot: TimerSnapshot,
        settings: StandPulseSettings,
        summary: DailyProgressSummary
    ) {
        self.date = date
        self.snapshot = snapshot
        self.settings = settings
        self.summary = summary
    }

    public static var placeholder: StandPulseWidgetEntry {
        let now = Date()
        let settings = StandPulseSettings.default
        let snapshot = TimerSnapshot(
            phase: .sitting,
            phaseStartDate: now.addingTimeInterval(-17 * 60),
            phaseEndDate: now.addingTimeInterval(28 * 60),
            totalDurationSeconds: 45 * 60,
            lastUpdated: now
        )
        let summary = DailyProgressSummary(
            todayCount: 7,
            dailyGoal: 10,
            currentStreakDays: 5,
            todayStandingSeconds: 35 * 60
        )
        return StandPulseWidgetEntry(
            date: now,
            snapshot: snapshot,
            settings: settings,
            summary: summary
        )
    }
}

public struct StandPulseTimelineProvider: TimelineProvider {
    private let store = SharedStore()

    public init() {}

    public func placeholder(in context: Context) -> StandPulseWidgetEntry {
        .placeholder
    }

    public func getSnapshot(in context: Context, completion: @escaping (StandPulseWidgetEntry) -> Void) {
        if context.isPreview {
            completion(.placeholder)
            return
        }
        completion(loadEntry(for: Date()))
    }

    public func getTimeline(in context: Context, completion: @escaping (Timeline<StandPulseWidgetEntry>) -> Void) {
        let now = Date()
        let settings = store.loadSettings()
        let snapshot = store.loadSnapshot(defaultSettings: settings)
        let summary = store.makeDailySummary(now: now)

        var entries: [StandPulseWidgetEntry] = [
            StandPulseWidgetEntry(date: now, snapshot: snapshot, settings: settings, summary: summary)
        ]

        // Pre-populate intermediate minute ticks so Smart Stack progress bar & minutes stay fresh.
        if let endDate = snapshot.phaseEndDate, endDate > now, snapshot.phase.isCountableTimer {
            let remaining = endDate.timeIntervalSince(now)
            let stepSeconds: TimeInterval = remaining <= 600 ? 60 : 300
            var cursor = now.addingTimeInterval(stepSeconds)
            var guardCount = 0
            while cursor < endDate && guardCount < 12 {
                entries.append(
                    StandPulseWidgetEntry(date: cursor, snapshot: snapshot, settings: settings, summary: summary)
                )
                cursor = cursor.addingTimeInterval(stepSeconds)
                guardCount += 1
            }
            // Add final transition entry at phase deadline.
            var deadlineSnapshot = snapshot
            if snapshot.phase == .sitting || snapshot.phase == .snoozed {
                deadlineSnapshot.phase = .reminding
                deadlineSnapshot.phaseEndDate = nil
            } else if snapshot.phase == .standing {
                deadlineSnapshot.phase = settings.autoStartNextSit ? .sitting : .standingComplete
            }
            entries.append(
                StandPulseWidgetEntry(date: endDate, snapshot: deadlineSnapshot, settings: settings, summary: summary)
            )
            let refreshDate = endDate.addingTimeInterval(5)
            completion(Timeline(entries: entries, policy: .after(refreshDate)))
        } else {
            let refreshDate = Calendar.current.date(byAdding: .minute, value: 15, to: now) ?? now.addingTimeInterval(900)
            completion(Timeline(entries: entries, policy: .after(refreshDate)))
        }
    }

    private func loadEntry(for date: Date) -> StandPulseWidgetEntry {
        let settings = store.loadSettings()
        let snapshot = store.loadSnapshot(defaultSettings: settings)
        let summary = store.makeDailySummary(now: date)
        return StandPulseWidgetEntry(date: date, snapshot: snapshot, settings: settings, summary: summary)
    }
}
