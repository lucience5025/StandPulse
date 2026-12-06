import SwiftUI

public struct iOSDashboardView: View {
    @ObservedObject var controller: StandPulseiOSController
    @ObservedObject private var engine: StandPulseEngine
    @ObservedObject private var connectivity: WatchConnectivityManager

    public init(controller: StandPulseiOSController) {
        self.controller = controller
        self._engine = ObservedObject(wrappedValue: controller.engine)
        self._connectivity = ObservedObject(wrappedValue: controller.connectivity)
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    connectionBanner
                    heroTimerCard
                    quickIntervalRow
                    todaySummaryCard
                }
                .padding()
            }
            .background(StandPulsePalette.oledBlack.ignoresSafeArea())
            .navigationTitle("StandPulse")
        }
    }

    private var connectionBanner: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(statusDotColor)
                .frame(width: 8, height: 8)
            Text(connectionLabel)
                .font(.system(.caption, design: .rounded).weight(.semibold))
                .foregroundStyle(.white)
            Spacer()
            if engine.settings.quickTestMode {
                Text("Quick-Test (sec)")
                    .font(.system(.caption2, design: .rounded).weight(.bold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(StandPulsePalette.amber.opacity(0.22))
                    .foregroundStyle(StandPulsePalette.amber)
                    .clipShape(Capsule())
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(StandPulsePalette.cardSurface)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private var heroTimerCard: some View {
        let phase = engine.snapshot.phase
        let remaining = engine.remainingSeconds()
        let progress = engine.progress()
        let accent = accentColor(for: phase)

        return VStack(spacing: 14) {
            HStack {
                Label(phaseHeadline(for: phase), systemImage: phaseIcon(for: phase))
                    .font(.system(.subheadline, design: .rounded).weight(.semibold))
                    .foregroundStyle(accent)
                Spacer()
                if let trigger = engine.snapshot.standTrigger, phase == .standing {
                    Text(trigger.badgeText)
                        .font(.system(.caption2, design: .rounded).weight(.semibold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(StandPulsePalette.mint.opacity(0.18))
                        .foregroundStyle(StandPulsePalette.mint)
                        .clipShape(Capsule())
                } else {
                    Text(engine.settings.activeHoursFormatted)
                        .font(.system(.caption2, design: .rounded))
                        .foregroundStyle(StandPulsePalette.secondaryText)
                }
            }

            if phase == .standing {
                ZStack {
                    CircularCountdownRing(progress: progress, ringColor: StandPulsePalette.mint, lineWidth: 12)
                        .frame(width: 170, height: 170)
                    VStack(spacing: 4) {
                        Text(TimeFormatter.mmss(from: remaining))
                            .font(.system(size: 40, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(.white)
                        Text("Alarm when finished")
                            .font(.system(.caption2, design: .rounded))
                            .foregroundStyle(StandPulsePalette.secondaryText)
                    }
                }
                .padding(.vertical, 4)
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    Text(phase == .reminding ? "Time to stand!" : TimeFormatter.mmss(from: remaining))
                        .font(.system(size: phase == .reminding ? 34 : 52, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(.white)

                    SegmentedProgressBar(
                        progress: phase == .idle ? 0 : progress,
                        fillColor: accent,
                        segments: 3,
                        height: 8
                    )

                    Text(phaseSubtext(for: phase))
                        .font(.system(.footnote, design: .rounded))
                        .foregroundStyle(StandPulsePalette.secondaryText)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            actionButtonsRow(for: phase)
        }
        .padding(18)
        .background(StandPulsePalette.cardSurface)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    @ViewBuilder
    private func actionButtonsRow(for phase: TimerPhase) -> some View {
        switch phase {
        case .idle:
            Button {
                controller.sendCommand(.startSession)
            } label: {
                Label("Start Session", systemImage: "play.fill")
                    .font(.system(.body, design: .rounded).weight(.semibold))
                    .foregroundStyle(.black)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(StandPulsePalette.mint)
                    .clipShape(Capsule())
            }

        case .sitting:
            HStack(spacing: 10) {
                Button {
                    controller.sendCommand(.pause)
                } label: {
                    Label("Pause", systemImage: "pause.fill")
                        .font(.system(.subheadline, design: .rounded).weight(.semibold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(StandPulsePalette.buttonSurface)
                        .clipShape(Capsule())
                }

                Button {
                    controller.sendCommand(.startStanding)
                } label: {
                    Label("Stand Now", systemImage: "figure.stand")
                        .font(.system(.subheadline, design: .rounded).weight(.semibold))
                        .foregroundStyle(StandPulsePalette.mint)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(StandPulsePalette.buttonSurface)
                        .clipShape(Capsule())
                }
            }

        case .paused, .quietHours:
            HStack(spacing: 10) {
                Button {
                    controller.sendCommand(.resume)
                } label: {
                    Label("Resume", systemImage: "play.fill")
                        .font(.system(.subheadline, design: .rounded).weight(.semibold))
                        .foregroundStyle(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(StandPulsePalette.mint)
                        .clipShape(Capsule())
                }

                Button {
                    controller.sendCommand(.startStanding)
                } label: {
                    Label("Stand Now", systemImage: "figure.stand")
                        .font(.system(.subheadline, design: .rounded).weight(.semibold))
                        .foregroundStyle(StandPulsePalette.mint)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(StandPulsePalette.buttonSurface)
                        .clipShape(Capsule())
                }
            }

        case .reminding, .snoozed:
            VStack(spacing: 10) {
                HStack(spacing: 10) {
                    Button {
                        controller.sendCommand(.startStanding)
                    } label: {
                        Text("Start standing")
                            .font(.system(.subheadline, design: .rounded).weight(.semibold))
                            .foregroundStyle(.black)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(StandPulsePalette.mint)
                            .clipShape(Capsule())
                    }

                    if engine.canSnooze {
                        Button {
                            controller.sendCommand(.snooze)
                        } label: {
                            Text("Snooze \(engine.settings.snoozeDurationFormatted)")
                                .font(.system(.subheadline, design: .rounded).weight(.semibold))
                                .foregroundStyle(StandPulsePalette.amber)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .background(StandPulsePalette.buttonSurface)
                                .clipShape(Capsule())
                        }
                    }
                }

                Button {
                    controller.sendCommand(.simulateStandUp)
                } label: {
                    Label("Simulate Watch Stand-Up", systemImage: "waveform.path.ecg")
                        .font(.system(.caption, design: .rounded).weight(.semibold))
                        .foregroundStyle(StandPulsePalette.mint)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .background(StandPulsePalette.mint.opacity(0.14))
                        .clipShape(Capsule())
                }
            }

        case .standing:
            HStack(spacing: 10) {
                Button {
                    controller.sendCommand(.addTwoMinutes)
                } label: {
                    Label(engine.settings.quickTestMode ? "+10 sec" : "+2 min", systemImage: "plus")
                        .font(.system(.subheadline, design: .rounded).weight(.semibold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(StandPulsePalette.buttonSurface)
                        .clipShape(Capsule())
                }

                Button {
                    controller.sendCommand(.doneEarly)
                } label: {
                    Label("Done early", systemImage: "checkmark")
                        .font(.system(.subheadline, design: .rounded).weight(.semibold))
                        .foregroundStyle(StandPulsePalette.mint)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(StandPulsePalette.buttonSurface)
                        .clipShape(Capsule())
                }
            }

        case .standingComplete:
            Button {
                controller.sendCommand(.dismissComplete)
            } label: {
                Text("Start Next Sit (\(engine.settings.sitIntervalFormatted))")
                    .font(.system(.body, design: .rounded).weight(.semibold))
                    .foregroundStyle(.black)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(StandPulsePalette.mint)
                    .clipShape(Capsule())
            }
        }
    }

    private var quickIntervalRow: some View {
        HStack(spacing: 10) {
            intervalChip(title: "Sit Every", value: engine.settings.sitIntervalFormatted, color: StandPulsePalette.mint)
            intervalChip(title: "Stand For", value: engine.settings.standDurationFormatted, color: StandPulsePalette.mint)
            intervalChip(title: "Snooze", value: engine.settings.snoozeDurationFormatted, color: StandPulsePalette.amber)
        }
    }

    private func intervalChip(title: String, value: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.system(.caption2, design: .rounded))
                .foregroundStyle(StandPulsePalette.secondaryText)
            Text(value)
                .font(.system(.headline, design: .rounded).weight(.bold))
                .foregroundStyle(color)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(StandPulsePalette.cardSurface)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private var todaySummaryCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("\(engine.dailySummary.todayCount) of \(engine.settings.dailyStandGoal) stands", systemImage: "chart.bar.fill")
                    .font(.system(.headline, design: .rounded))
                    .foregroundStyle(.white)
                Spacer()
                Label("\(engine.dailySummary.currentStreakDays)-day streak", systemImage: "flame.fill")
                    .font(.system(.caption, design: .rounded).weight(.semibold))
                    .foregroundStyle(StandPulsePalette.amber)
            }

            StandDotsRow(
                completed: engine.dailySummary.todayCount,
                goal: engine.settings.dailyStandGoal,
                dotSize: 10
            )
        }
        .padding(16)
        .background(StandPulsePalette.cardSurface)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var statusDotColor: Color {
        if connectivity.isReachable { return StandPulsePalette.mint }
        if connectivity.isCounterpartInstalled { return StandPulsePalette.amber }
        return StandPulsePalette.trackGray
    }

    private var connectionLabel: String {
        if connectivity.isReachable { return "Apple Watch Connected" }
        if connectivity.isCounterpartInstalled { return "Apple Watch Paired (Background Sync)" }
        return "Local Mode (Open Watch app to sync)"
    }

    private func accentColor(for phase: TimerPhase) -> Color {
        switch phase {
        case .reminding, .snoozed, .quietHours:
            return StandPulsePalette.amber
        default:
            return StandPulsePalette.mint
        }
    }

    private func phaseHeadline(for phase: TimerPhase) -> String {
        switch phase {
        case .idle: return "Ready"
        case .sitting: return "Sitting · Next stand"
        case .reminding: return "Reminder Active"
        case .snoozed: return "Snoozed · \(engine.snoozeProgressTitle)"
        case .standing: return "Standing Countdown"
        case .standingComplete: return "Stand Complete"
        case .paused: return "Session Paused"
        case .quietHours: return "Quiet Hours"
        }
    }

    private func phaseIcon(for phase: TimerPhase) -> String {
        switch phase {
        case .standing, .standingComplete: return "figure.stand"
        case .reminding, .snoozed: return "bell.badge.fill"
        case .paused: return "pause.circle.fill"
        case .quietHours: return "moon.fill"
        default: return "clock.fill"
        }
    }

    private func phaseSubtext(for phase: TimerPhase) -> String {
        switch phase {
        case .sitting:
            if let end = engine.snapshot.phaseEndDate {
                return "Stand reminder at \(TimeFormatter.clockTime(from: end))"
            }
            return "Active session"
        case .reminding:
            return engine.settings.autoDetectStandUp
                ? "Watch is detecting stand-up movement..."
                : "Take a \(engine.settings.standDurationFormatted) break."
        case .snoozed:
            return "\(engine.snoozeProgressTitle) · Detecting movement on Watch"
        case .quietHours:
            if let next = engine.snapshot.phaseEndDate {
                return "Paused outside active hours · Resumes at \(TimeFormatter.clockTime(from: next))"
            }
            return "Paused outside active hours"
        case .paused:
            return "Tap Resume to continue countdown"
        default:
            return "Tap Start Session to begin"
        }
    }
}
