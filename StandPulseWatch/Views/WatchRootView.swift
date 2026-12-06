import SwiftUI

public struct WatchRootView: View {
    @ObservedObject var engine: StandPulseEngine
    @ObservedObject var connectivity: WatchConnectivityManager
    let onTestAlert: () -> Void

    @State private var showSettings = false
    @State private var selectedTab = 0

    public init(
        engine: StandPulseEngine,
        connectivity: WatchConnectivityManager,
        onTestAlert: @escaping () -> Void
    ) {
        self.engine = engine
        self.connectivity = connectivity
        self.onTestAlert = onTestAlert
    }

    public var body: some View {
        NavigationStack {
            TabView(selection: $selectedTab) {
                activePhaseView
                    .tag(0)

                WatchProgressView(
                    engine: engine,
                    onOpenSettings: { showSettings = true }
                )
                .tag(1)
            }
            .tabViewStyle(.verticalPage)
            .navigationDestination(isPresented: $showSettings) {
                WatchSettingsView(engine: engine, onTestAlert: onTestAlert)
            }
        }
        .tint(StandPulsePalette.mint)
    }

    @ViewBuilder
    private var activePhaseView: some View {
        switch engine.snapshot.phase {
        case .idle, .sitting, .paused, .quietHours:
            SittingView(
                engine: engine,
                onOpenSettings: { showSettings = true }
            )
        case .reminding:
            ReminderView(engine: engine)
        case .snoozed:
            SnoozeView(engine: engine)
        case .standing:
            StandingView(engine: engine)
        case .standingComplete:
            StandingCompleteView(engine: engine)
        }
    }
}
