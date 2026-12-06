import SwiftUI

public struct iOSRootTabView: View {
    @ObservedObject var controller: StandPulseiOSController
    @State private var selectedTab = 0

    public init(controller: StandPulseiOSController) {
        self.controller = controller
    }

    public var body: some View {
        TabView(selection: $selectedTab) {
            iOSDashboardView(controller: controller)
                .tabItem {
                    Label("Status", systemImage: "figure.stand")
                }
                .tag(0)

            iOSSettingsView(controller: controller)
                .tabItem {
                    Label("Settings", systemImage: "gearshape.fill")
                }
                .tag(1)

            iOSHistoryView(controller: controller)
                .tabItem {
                    Label("History", systemImage: "chart.bar.fill")
                }
                .tag(2)
        }
        .tint(StandPulsePalette.mint)
    }
}
