import Foundation
import UserNotifications

@MainActor
public final class WatchNotificationScheduler {
    public static let shared = WatchNotificationScheduler()

    public enum Category {
        public static let standReminder = "STAND_REMINDER"
        public static let standComplete = "STAND_COMPLETE"
    }

    public enum Action {
        public static let startStanding = "ACTION_START_STANDING"
        public static let snooze = "ACTION_SNOOZE"
        public static let startNextSit = "ACTION_START_NEXT_SIT"
        public static let done = "ACTION_DONE"
    }

    private enum RequestID {
        static let phaseDeadline = "standpulse.phase.deadline"
    }

    private let center = UNUserNotificationCenter.current()

    private init() {}

    public func registerCategories() {
        let startStandingAction = UNNotificationAction(
            identifier: Action.startStanding,
            title: "Start standing",
            options: [.foreground]
        )
        let snoozeAction = UNNotificationAction(
            identifier: Action.snooze,
            title: "Snooze",
            options: []
        )
        let reminderCategory = UNNotificationCategory(
            identifier: Category.standReminder,
            actions: [startStandingAction, snoozeAction],
            intentIdentifiers: [],
            options: [.customDismissAction]
        )

        let nextSitAction = UNNotificationAction(
            identifier: Action.startNextSit,
            title: "Start next sit",
            options: [.foreground]
        )
        let doneAction = UNNotificationAction(
            identifier: Action.done,
            title: "Done",
            options: []
        )
        let completeCategory = UNNotificationCategory(
            identifier: Category.standComplete,
            actions: [nextSitAction, doneAction],
            intentIdentifiers: [],
            options: []
        )

        center.setNotificationCategories([reminderCategory, completeCategory])
    }

    public func requestAuthorization() {
        center.requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
    }

    public func syncNotifications(for snapshot: TimerSnapshot, settings: StandPulseSettings) {
        center.removePendingNotificationRequests(withIdentifiers: [RequestID.phaseDeadline])

        guard let endDate = snapshot.phaseEndDate else { return }
        let interval = endDate.timeIntervalSinceNow
        guard interval > 1.0 else { return }

        let content = UNMutableNotificationContent()
        content.interruptionLevel = .timeSensitive

        switch snapshot.phase {
        case .sitting:
            content.title = "Time to stand"
            content.body = "Take a \(settings.standDurationFormatted) break. Detecting movement..."
            content.categoryIdentifier = Category.standReminder
            content.sound = notificationSound(for: .standReminder, mode: settings.alertMode)

        case .reminding:
            content.title = "Still time to stand"
            content.body = "Snoozing for \(settings.snoozeDurationFormatted) unless you stand up."
            content.categoryIdentifier = Category.standReminder
            content.sound = notificationSound(for: .snoozeReminder, mode: settings.alertMode)

        case .snoozed:
            content.title = "Snooze finished — Time to stand"
            content.body = "Take a \(settings.standDurationFormatted) break."
            content.categoryIdentifier = Category.standReminder
            content.sound = notificationSound(for: .snoozeReminder, mode: settings.alertMode)

        case .standing:
            content.title = "Stand countdown complete"
            content.body = settings.autoStartNextSit
                ? "Great job! Your next \(settings.sitIntervalFormatted) sit timer has started."
                : "Great job! Tap to start your next sit interval."
            content.categoryIdentifier = Category.standComplete
            content.sound = notificationSound(for: .standComplete, mode: settings.alertMode)

        case .quietHours:
            content.title = "StandPulse Active Hours"
            content.body = "Stand reminders resumed for today."
            content.sound = .default

        case .idle, .paused, .standingComplete:
            return
        }

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
        let request = UNNotificationRequest(
            identifier: RequestID.phaseDeadline,
            content: content,
            trigger: trigger
        )
        center.add(request, withCompletionHandler: nil)
    }

    private func notificationSound(for event: AlertEvent, mode: AlertMode) -> UNNotificationSound? {
        guard mode.includesSound else {
            // Note: watchOS delivers haptic wrist taps for notifications with .default sound when Watch is on Silent Mode.
            return mode.includesHaptic ? .default : nil
        }

        let fileName: String
        switch event {
        case .standReminder, .snoozeReminder:
            fileName = "stand_reminder.wav"
        case .standComplete:
            fileName = "stand_complete.wav"
        }
        return UNNotificationSound(named: UNNotificationSoundName(rawValue: fileName))
    }
}
