import Combine
import Foundation
import UserNotifications
import WatchKit
import WidgetKit

@MainActor
public final class StandPulseWatchController: NSObject, ObservableObject {
    public static let shared = StandPulseWatchController()

    public let engine: StandPulseEngine
    public let connectivity: WatchConnectivityManager
    private let motionDetector = CoreMotionStandDetector()
    private let alertService = WatchAlertService.shared
    private let notificationScheduler = WatchNotificationScheduler.shared

    private var tickerCancellable: AnyCancellable?
    private var cancellables: Set<AnyCancellable> = []

    private override init() {
        self.engine = StandPulseEngine()
        self.connectivity = WatchConnectivityManager()
        super.init()

        wireCallbacks()
    }

    private func wireCallbacks() {
        UNUserNotificationCenter.current().delegate = self
        notificationScheduler.registerCategories()
        notificationScheduler.requestAuthorization()

        engine.onPlayAlert = { [weak self] event, mode in
            self?.alertService.playAlert(event, mode: mode)
        }

        engine.onScheduleNotifications = { [weak self] snapshot, settings in
            guard let self else { return }
            self.notificationScheduler.syncNotifications(for: snapshot, settings: settings)
            if snapshot.phase == .sitting || snapshot.phase == .snoozed || snapshot.phase == .standing {
                self.alertService.scheduleSmartAlarm(at: snapshot.phaseEndDate)
            } else {
                self.alertService.scheduleSmartAlarm(at: nil)
            }
        }

        engine.onDetectionActiveChanged = { [weak self] active in
            self?.motionDetector.setDetectionActive(active)
        }

        engine.onStateChanged = { [weak self] snapshot, settings, records in
            guard let self else { return }
            let envelope = SyncEnvelope(
                settings: settings,
                snapshot: snapshot,
                records: records,
                command: nil,
                sentAt: Date()
            )
            self.connectivity.sendState(envelope)
            WidgetCenter.shared.reloadAllTimelines()
        }

        motionDetector.onMotionSample = { [weak self] sample in
            self?.engine.handleMotionSample(sample)
        }

        alertService.onScheduledAlarmFired = { [weak self] in
            self?.handleScheduledAlarmSessionStarted()
        }

        connectivity.onReceiveEnvelope = { [weak self] envelope in
            guard let self else { return }
            if let cmd = envelope.command {
                self.engine.applyRemoteCommand(cmd, at: Date())
            } else {
                self.engine.applySyncedState(
                    settings: envelope.settings,
                    snapshot: envelope.snapshot,
                    records: envelope.records
                )
                if let incomingSettings = envelope.settings {
                    self.engine.updateSettings(incomingSettings, at: Date())
                }
            }
        }

        // Start a lightweight 1-second publisher to drive countdown UI and phase transitions while active.
        tickerCancellable = Timer.publish(every: 1.0, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] now in
                self?.engine.tick(now: now)
            }
    }

    public func handleBecomeActive() {
        engine.reconcileAfterWake(now: Date())
        motionDetector.setDetectionActive(engine.isDetectingMovement)
        if engine.snapshot.phase == .sitting ||
           engine.snapshot.phase == .snoozed ||
           engine.snapshot.phase == .standing {
            alertService.scheduleSmartAlarm(at: engine.snapshot.phaseEndDate)
        }
        connectivity.sendState(engine.makeSyncEnvelope())
    }

    public func handleScheduledAlarmSessionStarted() {
        engine.reconcileAfterWake(now: Date())
        motionDetector.setDetectionActive(engine.isDetectingMovement)
    }

    public func testAlert() {
        alertService.playAlert(.standReminder, mode: engine.settings.alertMode)
    }
}

extension StandPulseWatchController: UNUserNotificationCenterDelegate {
    nonisolated public func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        Task { @MainActor in
            self.engine.reconcileAfterWake(now: Date())
        }
        completionHandler([.banner, .sound, .list])
    }

    nonisolated public func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let actionId = response.actionIdentifier
        Task { @MainActor in
            self.engine.reconcileAfterWake(now: Date())
            switch actionId {
            case WatchNotificationScheduler.Action.startStanding:
                self.engine.startStanding(trigger: .manual, at: Date())
            case WatchNotificationScheduler.Action.snooze:
                self.engine.snooze(at: Date())
            case WatchNotificationScheduler.Action.startNextSit:
                if self.engine.snapshot.phase == .standingComplete {
                    self.engine.dismissStandingComplete(at: Date())
                } else if self.engine.snapshot.phase == .idle {
                    self.engine.startSession(at: Date())
                }
            default:
                break
            }
            completionHandler()
        }
    }
}
