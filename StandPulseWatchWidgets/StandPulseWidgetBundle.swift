import SwiftUI
import WidgetKit

@main
struct StandPulseWidgetBundle: WidgetBundle {
    var body: some Widget {
        StandPulseCountdownWidget()
        StandPulseProgressWidget()
    }
}
