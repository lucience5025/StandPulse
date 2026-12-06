import Charts
import SwiftUI

public struct iOSHistoryView: View {
    @ObservedObject var controller: StandPulseiOSController
    @ObservedObject private var engine: StandPulseEngine

    public init(controller: StandPulseiOSController) {
        self.controller = controller
        self._engine = ObservedObject(wrappedValue: controller.engine)
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    summaryCardsRow
                    weeklyChartCard
                    recentSessionsCard
                }
                .padding()
            }
            .background(StandPulsePalette.oledBlack.ignoresSafeArea())
            .navigationTitle("History")
        }
    }

    private var summaryCardsRow: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 6) {
                Text("\(engine.dailySummary.todayCount) / \(engine.settings.dailyStandGoal)")
                    .font(.system(.title2, design: .rounded).weight(.bold))
                    .foregroundStyle(StandPulsePalette.mint)
                Text("Today")
                    .font(.system(.caption, design: .rounded))
                    .foregroundStyle(StandPulsePalette.secondaryText)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .background(StandPulsePalette.cardSurface)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 4) {
                    Image(systemName: "flame.fill")
                        .foregroundStyle(StandPulsePalette.amber)
                    Text("\(engine.dailySummary.currentStreakDays)d")
                        .font(.system(.title2, design: .rounded).weight(.bold))
                        .foregroundStyle(.white)
                }
                Text("Streak")
                    .font(.system(.caption, design: .rounded))
                    .foregroundStyle(StandPulsePalette.secondaryText)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .background(StandPulsePalette.cardSurface)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

            VStack(alignment: .leading, spacing: 6) {
                let mins = Int(round(Double(engine.dailySummary.todayStandingSeconds) / 60.0))
                Text("\(mins)m")
                    .font(.system(.title2, design: .rounded).weight(.bold))
                    .foregroundStyle(.white)
                Text("Stood")
                    .font(.system(.caption, design: .rounded))
                    .foregroundStyle(StandPulsePalette.secondaryText)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .background(StandPulsePalette.cardSurface)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
    }

    private var weeklyChartCard: some View {
        let buckets = engine.weeklyBuckets

        return VStack(alignment: .leading, spacing: 12) {
            Text("Last 7 Days")
                .font(.system(.headline, design: .rounded))
                .foregroundStyle(.white)

            Chart(buckets) { bucket in
                BarMark(
                    x: .value("Day", bucket.weekdayShort),
                    y: .value("Stands", bucket.count)
                )
                .foregroundStyle(StandPulsePalette.mint.gradient)
                .cornerRadius(6)
            }
            .frame(height: 170)
            .chartYAxis {
                AxisMarks(position: .leading)
            }
        }
        .padding(16)
        .background(StandPulsePalette.cardSurface)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private var recentSessionsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Recent Stand Sessions")
                .font(.system(.headline, design: .rounded))
                .foregroundStyle(.white)

            if engine.history.isEmpty {
                Text("No completed stand sessions yet. Start a session on your Watch or tap Stand Now to log your first break.")
                    .font(.system(.subheadline, design: .rounded))
                    .foregroundStyle(StandPulsePalette.secondaryText)
                    .padding(.vertical, 8)
            } else {
                ForEach(engine.history.prefix(20)) { record in
                    HStack(spacing: 12) {
                        Circle()
                            .fill(StandPulsePalette.mint.opacity(0.18))
                            .frame(width: 34, height: 34)
                            .overlay {
                                Image(systemName: record.trigger == .autoDetected ? "figure.stand" : "hand.tap.fill")
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundStyle(StandPulsePalette.mint)
                            }

                        VStack(alignment: .leading, spacing: 2) {
                            Text("Stood \(record.durationLabel)")
                                .font(.system(.subheadline, design: .rounded).weight(.semibold))
                                .foregroundStyle(.white)
                            Text("\(formattedTimestamp(record.completedAt)) · \(record.trigger.badgeText)")
                                .font(.system(.caption, design: .rounded))
                                .foregroundStyle(StandPulsePalette.secondaryText)
                        }

                        Spacer()

                        if record.snoozesUsed > 0 {
                            Text("\(record.snoozesUsed) snooze\(record.snoozesUsed == 1 ? "" : "s")")
                                .font(.system(.caption2, design: .rounded))
                                .foregroundStyle(StandPulsePalette.amber)
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(StandPulsePalette.cardSurface)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private func formattedTimestamp(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .short
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }
}
