import SwiftUI
import WidgetKit

public struct StandPulseCountdownWidget: Widget {
    public let kind = "StandPulseCountdownWidget"

    public init() {}

    public var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: StandPulseTimelineProvider()) { entry in
            CountdownWidgetView(entry: entry)
                .containerBackground(for: .widget) {
                    StandPulsePalette.cardSurface
                }
        }
        .configurationDisplayName("StandPulse Timer")
        .description("Live countdown to your next stand-up break or standing alarm.")
        .supportedFamilies([
            .accessoryRectangular,
            .accessoryCircular,
            .accessoryInline,
            .accessoryCorner
        ])
    }
}

public struct StandPulseProgressWidget: Widget {
    public let kind = "StandPulseProgressWidget"

    public init() {}

    public var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: StandPulseTimelineProvider()) { entry in
            ProgressWidgetView(entry: entry)
                .containerBackground(for: .widget) {
                    StandPulsePalette.cardSurface
                }
        }
        .configurationDisplayName("Daily Stands & Streak")
        .description("Track today's stand progress dots and active streak.")
        .supportedFamilies([
            .accessoryRectangular,
            .accessoryCircular
        ])
    }
}

private struct CountdownWidgetView: View {
    let entry: StandPulseWidgetEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        switch family {
        case .accessoryRectangular:
            rectangularView
        case .accessoryCircular:
            circularView
        case .accessoryInline:
            inlineView
        case .accessoryCorner:
            cornerView
        @unknown default:
            rectangularView
        }
    }

    private var rectangularView: some View {
        let remaining = entry.snapshot.remainingSeconds(at: entry.date)
        let progress = entry.snapshot.progress(at: entry.date)
        let accent = accentColor

        return VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 4) {
                Image(systemName: "figure.stand")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(accent)
                Text("StandPulse")
                    .font(.system(.caption2, design: .rounded).weight(.semibold))
                    .foregroundStyle(.white)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(StandPulsePalette.secondaryText)
            }

            if let end = entry.snapshot.phaseEndDate,
               entry.snapshot.phase.isCountableTimer,
               end > entry.date,
               remaining <= 120 {
                Text(end, style: .timer)
                    .font(.system(.title3, design: .rounded).weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(.white)
            } else {
                Text(primaryHeadline(remaining: remaining))
                    .font(.system(.title3, design: .rounded).weight(.bold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
            }

            Text(phaseLabel)
                .font(.system(size: 10, design: .rounded))
                .foregroundStyle(StandPulsePalette.secondaryText)
                .lineLimit(1)

            SegmentedProgressBar(
                progress: progress,
                fillColor: accent,
                segments: 3,
                height: 4
            )
            .padding(.top, 1)
        }
        .padding(.vertical, 2)
    }

    private var circularView: some View {
        let remaining = entry.snapshot.remainingSeconds(at: entry.date)
        let progress = entry.snapshot.progress(at: entry.date)

        return Gauge(value: 1.0 - progress) {
            Image(systemName: "figure.stand")
        } currentValueLabel: {
            Text(shortGaugeText(remaining: remaining))
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .monospacedDigit()
        }
        .gaugeStyle(.accessoryCircular)
        .tint(accentColor)
    }

    private var inlineView: some View {
        let remaining = entry.snapshot.remainingSeconds(at: entry.date)
        return Label {
            Text("\(phaseLabel): \(shortInlineText(remaining: remaining))")
        } icon: {
            Image(systemName: "figure.stand")
        }
    }

    private var cornerView: some View {
        let remaining = entry.snapshot.remainingSeconds(at: entry.date)
        let progress = entry.snapshot.progress(at: entry.date)

        return Text(shortGaugeText(remaining: remaining))
            .font(.system(.headline, design: .rounded).weight(.bold))
            .foregroundStyle(accentColor)
            .widgetLabel {
                Gauge(value: 1.0 - progress) {
                    Text(phaseLabel)
                }
                .tint(accentColor)
            }
    }

    private var accentColor: Color {
        switch entry.snapshot.phase {
        case .reminding, .snoozed, .quietHours:
            return StandPulsePalette.amber
        default:
            return StandPulsePalette.mint
        }
    }

    private var phaseLabel: String {
        switch entry.snapshot.phase {
        case .sitting: return "Next stand"
        case .reminding: return "Time to stand"
        case .snoozed: return "Snoozed"
        case .standing: return "Standing"
        case .standingComplete: return "Stand complete"
        case .paused: return "Paused"
        case .quietHours: return "Quiet hours"
        case .idle: return "Ready"
        }
    }

    private func primaryHeadline(remaining: TimeInterval) -> String {
        switch entry.snapshot.phase {
        case .reminding:
            return "Stand up"
        case .paused:
            return "Paused"
        case .quietHours:
            return "Quiet"
        case .idle:
            return entry.settings.sitIntervalFormatted
        case .standingComplete:
            return "Done"
        default:
            return TimeFormatter.compactMinutes(from: remaining)
        }
    }

    private func shortGaugeText(remaining: TimeInterval) -> String {
        switch entry.snapshot.phase {
        case .reminding: return "UP"
        case .paused: return "||"
        case .idle: return "\(entry.settings.sitIntervalMinutes)m"
        case .quietHours: return "ZZ"
        case .standingComplete: return "OK"
        default:
            if remaining < 60 {
                return "\(max(1, Int(ceil(remaining))))s"
            }
            return "\(max(1, Int(ceil(remaining / 60.0))))m"
        }
    }

    private func shortInlineText(remaining: TimeInterval) -> String {
        switch entry.snapshot.phase {
        case .reminding: return "Now"
        case .paused: return "Paused"
        default: return TimeFormatter.compactMinutes(from: remaining)
        }
    }
}

private struct ProgressWidgetView: View {
    let entry: StandPulseWidgetEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        switch family {
        case .accessoryCircular:
            Gauge(value: entry.summary.completionFraction) {
                Text("Stand")
            } currentValueLabel: {
                Text("\(entry.summary.todayCount)/\(entry.summary.dailyGoal)")
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .monospacedDigit()
            }
            .gaugeStyle(.accessoryCircular)
            .tint(StandPulsePalette.mint)

        default:
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 5) {
                    Image(systemName: "chart.bar.fill")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(StandPulsePalette.mint)
                    Text("\(entry.summary.todayCount) of \(entry.summary.dailyGoal) stands")
                        .font(.system(.caption, design: .rounded).weight(.semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                }

                StandDotsRow(
                    completed: entry.summary.todayCount,
                    goal: entry.summary.dailyGoal,
                    dotSize: 6
                )

                HStack(spacing: 4) {
                    Image(systemName: "flame.fill")
                        .font(.system(size: 10))
                        .foregroundStyle(StandPulsePalette.amber)
                    Text("\(entry.summary.currentStreakDays)-day streak")
                        .font(.system(size: 10, design: .rounded))
                        .foregroundStyle(StandPulsePalette.secondaryText)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 2)
        }
    }
}
