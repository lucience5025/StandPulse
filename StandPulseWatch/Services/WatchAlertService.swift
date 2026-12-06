import AVFoundation
import Foundation
import WatchKit

@MainActor
public final class WatchAlertService: NSObject {
    public static let shared = WatchAlertService()

    private var scheduledSession: WKExtendedRuntimeSession?
    private var activeSession: WKExtendedRuntimeSession?
    private var audioPlayer: AVAudioPlayer?
    private var repeatPulseCount = 0

    /// Callback invoked when a scheduled alarm session wakes up in the background.
    public var onScheduledAlarmFired: (() -> Void)?

    private override init() {
        super.init()
    }

    public func scheduleSmartAlarm(at date: Date?) {
        guard WKApplication.shared().applicationState == .active else {
            return
        }

        invalidateScheduledSessionIfActive()

        guard let date else { return }
        let interval = date.timeIntervalSinceNow
        // WKExtendedRuntimeSession smart alarm supports scheduling 1s..36h in advance.
        guard interval > 2.0 && interval <= 35.5 * 3600 else {
            return
        }

        let session = WKExtendedRuntimeSession()
        session.delegate = self
        self.scheduledSession = session
        session.start(at: date)
    }

    public func cancelAllScheduledSessions() {
        invalidateScheduledSessionIfActive()
        if let activeSession, activeSession.state == .running {
            activeSession.invalidate()
            self.activeSession = nil
        }
    }

    /// Must be called synchronously inside `WKApplicationDelegate.handle(_:)` so watchOS keeps the session alive.
    public func adoptBackgroundSession(_ session: WKExtendedRuntimeSession) {
        session.delegate = self
        self.activeSession = session
    }

    public func playAlert(_ event: AlertEvent, mode: AlertMode) {
        repeatPulseCount = 0

        if mode.includesHaptic {
            playHaptic(for: event)
        }
        if mode.includesSound {
            playBundledChime(for: event)
        }
    }

    private func playHaptic(for event: AlertEvent) {
        let hapticType: WKHapticType
        switch event {
        case .standReminder:
            hapticType = .directionUp
        case .snoozeReminder:
            hapticType = .notification
        case .standComplete:
            hapticType = .success
        }

        if let session = activeSession, session.state == .running {
            session.notifyUser(hapticType: hapticType) { [weak self] _ in
                guard let self else { return 0 }
                self.repeatPulseCount += 1
                // Gently repeat up to 3 pulses separated by 4 seconds if unacknowledged.
                return self.repeatPulseCount < 3 ? 4.0 : 0
            }
        } else {
            WKInterfaceDevice.current().play(hapticType)
        }
    }

    private func playBundledChime(for event: AlertEvent) {
        let resourceName: String
        switch event {
        case .standReminder, .snoozeReminder:
            resourceName = "stand_reminder"
        case .standComplete:
            resourceName = "stand_complete"
        }

        guard let url = Bundle.main.url(forResource: resourceName, withExtension: "wav") else {
            return
        }

        do {
            let audioSession = AVAudioSession.sharedInstance()
            try audioSession.setCategory(.playback, mode: .default, options: [.mixWithOthers])
            try audioSession.setActive(true)

            let player = try AVAudioPlayer(contentsOf: url)
            player.prepareToPlay()
            player.play()
            self.audioPlayer = player
        } catch {
            // Audio playback failed (e.g. hardware muted or simulator limitation); haptic/notification still fires.
        }
    }

    private func invalidateScheduledSessionIfActive() {
        guard WKApplication.shared().applicationState == .active else { return }
        if let existing = scheduledSession {
            if existing.state == .scheduled || existing.state == .running {
                existing.invalidate()
            }
            scheduledSession = nil
        }
    }
}

extension WatchAlertService: WKExtendedRuntimeSessionDelegate {
    nonisolated public func extendedRuntimeSessionDidStart(_ extendedRuntimeSession: WKExtendedRuntimeSession) {
        Task { @MainActor in
            self.activeSession = extendedRuntimeSession
            self.onScheduledAlarmFired?()
        }
    }

    nonisolated public func extendedRuntimeSessionWillExpire(_ extendedRuntimeSession: WKExtendedRuntimeSession) {
        Task { @MainActor in
            if self.activeSession === extendedRuntimeSession {
                self.activeSession = nil
            }
        }
    }

    nonisolated public func extendedRuntimeSession(
        _ extendedRuntimeSession: WKExtendedRuntimeSession,
        didInvalidateWith reason: WKExtendedRuntimeSessionInvalidationReason,
        error: Error?
    ) {
        Task { @MainActor in
            if self.scheduledSession === extendedRuntimeSession {
                self.scheduledSession = nil
            }
            if self.activeSession === extendedRuntimeSession {
                self.activeSession = nil
            }
        }
    }
}
