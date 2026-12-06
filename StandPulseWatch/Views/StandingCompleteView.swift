import SwiftUI

public struct StandingCompleteView: View {
    @ObservedObject var engine: StandPulseEngine

    public init(engine: StandPulseEngine) {
        self.engine = engine
    }

    public var body: some View {
        VStack(spacing: 8) {
            Circle()
                .fill(StandPulsePalette.mint.opacity(0.2))
                .frame(width: 44, height: 44)
                .overlay {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 26))
                        .foregroundStyle(StandPulsePalette.mint)
                }

            Text("Stand complete!")
                .font(.system(.headline, design: .rounded).weight(.bold))
                .foregroundStyle(.white)

            Text("\(engine.dailySummary.todayCount) of \(engine.settings.dailyStandGoal) today")
                .font(.system(.caption2, design: .rounded))
                .foregroundStyle(StandPulsePalette.secondaryText)

            StandDotsRow(
                completed: engine.dailySummary.todayCount,
                goal: engine.settings.dailyStandGoal,
                dotSize: 6
            )

            Spacer(minLength: 4)

            Button {
                engine.dismissStandingComplete()
            } label: {
                Text("Start sitting (\(engine.settings.sitIntervalFormatted))")
                    .font(.system(.footnote, design: .rounded).weight(.semibold))
                    .foregroundStyle(.black)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 9)
                    .background(StandPulsePalette.mint)
                    .clipShape(Capsule())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(StandPulsePalette.oledBlack)
    }
}
