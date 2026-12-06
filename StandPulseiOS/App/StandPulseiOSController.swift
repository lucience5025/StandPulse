import Combine
import Foundation

@MainActor
public final class StandPulseiOSController: ObservableObject {
    public let engine: StandPulseEngine
    public let connectivity: WatchConnectivityManager

    private var tickerCancellable: AnyCancellable?
    private var isApplyingRemote = false

    public init() {
        self.engine = StandPulseEngine()
        self.connectivity = WatchConnectivityManager()

        engine.onPlayAlert = { [weak self] event, mode in
            guard let self, !self.isApplyingRemote else { return }
            iOSAlertService.shared.playAlert(event, mode: mode)
        }

        engine.onStateChanged = { [weak self] snapshot, settings, records in
            guard let self, !self.isApplyingRemote else { return }
            let envelope = SyncEnvelope(
                settings: settings,
                snapshot: snapshot,
                records: records,
                command: nil,
                sentAt: Date()
            )
            self.connectivity.sendState(envelope)
        }

        connectivity.onReceiveEnvelope = { [weak self] envelope in
            guard let self else { return }
            self.isApplyingRemote = true
            self.engine.applySyncedState(
                settings: envelope.settings,
                snapshot: envelope.snapshot,
                records: envelope.records
            )
            self.isApplyingRemote = false
        }

        tickerCancellable = Timer.publish(every: 1.0, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] now in
                self?.engine.tick(now: now)
            }
    }

    public func sendCommand(_ command: RemoteCommand) {
        engine.applyRemoteCommand(command, at: Date())
        connectivity.sendCommand(command)
    }

    public func updateSettings(_ updated: StandPulseSettings) {
        engine.updateSettings(updated, at: Date())
        connectivity.sendState(SyncEnvelope(settings: updated, sentAt: Date()))
    }

    public func testAlert() {
        iOSAlertService.shared.playAlert(.standReminder, mode: engine.settings.alertMode)
    }
}
