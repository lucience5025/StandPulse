import Foundation
import WatchKit

public final class StandPulseWatchAppDelegate: NSObject, WKApplicationDelegate {
    public func applicationDidFinishLaunching() {
        MainActor.assumeIsolated {
            _ = StandPulseWatchController.shared
        }
    }

    public func applicationDidBecomeActive() {
        MainActor.assumeIsolated {
            StandPulseWatchController.shared.handleBecomeActive()
        }
    }

    public func handle(_ extendedRuntimeSession: WKExtendedRuntimeSession) {
        // Assign delegate synchronously before returning so watchOS keeps the alarm session alive.
        MainActor.assumeIsolated {
            WatchAlertService.shared.adoptBackgroundSession(extendedRuntimeSession)
            StandPulseWatchController.shared.handleScheduledAlarmSessionStarted()
        }
    }
}
