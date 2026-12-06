import SwiftUI
import WatchKit

@main
struct StandPulseWatchApp: App {
    @WKApplicationDelegateAdaptor(StandPulseWatchAppDelegate.self)
    private var appDelegate

    @StateObject private var controller = StandPulseWatchController.shared

    var body: some Scene {
        WindowGroup {
            WatchRootView(
                engine: controller.engine,
                connectivity: controller.connectivity,
                onTestAlert: { controller.testAlert() }
            )
            .preferredColorScheme(.dark)
        }
    }
}
