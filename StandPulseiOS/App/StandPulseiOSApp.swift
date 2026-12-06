import SwiftUI

@main
struct StandPulseiOSApp: App {
    @StateObject private var controller = StandPulseiOSController()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            iOSRootTabView(controller: controller)
                .preferredColorScheme(.dark)
                .onChange(of: scenePhase) { _, newPhase in
                    if newPhase == .active {
                        controller.engine.reconcileAfterWake(now: Date())
                    }
                }
        }
    }
}
