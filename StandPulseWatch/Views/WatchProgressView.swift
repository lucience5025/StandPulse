import SwiftUI

public struct WatchProgressView: View {
    @ObservedObject var engine: StandPulseEngine
    let onOpenSettings: () -> Void

    public init(engine: StandPulseEngine, onOpenSettings: @escaping () -> Void) {
        self.engine = engine
        self.onOpenSettings = onOpenSettings
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("StandPulse")
                        .font(.system(.caption, design: .rounded).weight(.semibold))
                        .foregroundStyle(StandPulsePalette.mint)
                    Spacer()
                    Button(action: onOpenSettings) {
                        Image(systemName: "gearshape.fill")
                            .font(.system(size: 13))
                            .foregroundStyle(StandPulsePalette.secondaryText)
                    }
                    .buttonStyle(.plain)
                }

                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 6) {
                        Image(systemName: "chart.bar.fill")
                            .font(.system(size: 13))
                            .foregroundStyle(StandPulsePalette.mint)
                        Text("\(engine.dailySummary.todayCount) of \(engine.settings.dailyStandGoal) stands")
                            .font(.system(.subheadline, design: .rounded).weight(.semibold))
                            .foregroundStyle(.white)
                    }

                    StandDotsRow(
                        completed: engine.dailySummary.todayCount,
                        goal: engine.settings.dailyStandGoal,
                        dotSize: 8
                    )

                    HStack(spacing: 6) {
                        Image(systemName: "flame.fill")
                            .font(.system(size: 12))
                            .foregroundStyle(StandPulsePalette.amber)
                        Text("\(engine.dailySummary.currentStreakDays)-day streak")
                            .font(.system(.caption2, design: .rounded))
                            .foregroundStyle(.white.opacity(0.9))
                        Spacer()
                        Text("\(todayMinutes)m total")
                            .font(.system(.caption2, design: .rounded))
                            .foregroundStyle(StandPulsePalette.secondaryText)
                    }
                }
                .padding(10)
                .background(StandPulsePalette.cardSurface)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                if !engine.dailySummary.recentRecords.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Recent")
                            .font(.system(.caption2, design: .rounded).weight(.semibold))
                            .foregroundStyle(StandPulsePalette.secondaryText)

                        ForEach(engine.dailySummary.recentRecords.prefix(4)) { record in
                            HStack {
                                Image(systemName: record.trigger == .autoDetected ? "figure.stand" : "hand.tap")
                                    .font(.system(size: 11))
                                    .foregroundStyle(StandPulsePalette.mint)
                                Text(TimeFormatter.clockTime(from: record.completedAt))
                                    .font(.system(.caption2, design: .rounded))
                                    .monospacedDigit()
                                Spacer()
                                Text(record.durationLabel)
                                    .font(.system(.caption2, design: .rounded).weight(.medium))
                                    .foregroundStyle(StandPulsePalette.secondaryText)
                            }
                        }
                    }
                    .padding(10)
                    .background(StandPulsePalette.cardSurface)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
            }
            .padding(.horizontal, 6)
            .padding(.bottom, 10)
        }
        .background(StandPulsePalette.oledBlack)
    }

    private var todayMinutes: Int {
        Int(round(Double(engine.dailySummary.todayStandingSeconds) / 60.0))
    }
}
