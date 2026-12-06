import SwiftUI

public struct SittingView: View {
    @ObservedObject var engine: StandPulseEngine
    let onOpenSettings: () -> Void

    public init(engine: StandPulseEngine, onOpenSettings: @escaping () -> Void) {
        self.engine = engine
        self.onOpenSettings = onOpenSettings
    }

    public var body: some View {
        let phase = engine.snapshot.phase
        let remaining = engine.remainingSeconds()
        let progress = engine.progress()

        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("StandPulse")
                    .font(.system(.caption, design: .rounded).weight(.semibold))
                    .foregroundStyle(StandPulsePalette.mint)
                Spacer()
                if engine.settings.quickTestMode {
                    Text("TEST")
                        .font(.system(size: 9, weight: .bold, design: .rounded))
                        .padding(.horizontal, 5)
                        .padding(.vertical, 2)
                        .background(StandPulsePalette.amber.opacity(0.25))
                        .foregroundStyle(StandPulsePalette.amber)
                        .clipShape(Capsule())
                }
            }

            if let banner = engine.lastCompletedBanner {
                HStack(spacing: 4) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.caption2)
                    Text("Stand logged (\(banner.durationLabel))")
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                }
                .foregroundStyle(StandPulsePalette.mint)
                .onTapGesture {
                    engine.dismissBanner()
                }
            } else {
                Text(headerSubtitle(for: phase))
                    .font(.system(.caption, design: .rounded))
                    .foregroundStyle(phase == .quietHours ? StandPulsePalette.amber : .white.opacity(0.85))
            }

            Text(TimeFormatter.mmss(from: remaining))
                .font(.system(size: 40, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(phase == .paused ? .white.opacity(0.6) : .white)
                .minimumScaleFactor(0.75)
                .lineLimit(1)

            SegmentedProgressBar(
                progress: phase == .idle ? 0 : progress,
                fillColor: phase == .quietHours ? StandPulsePalette.amber : StandPulsePalette.mint,
                segments: 3,
                height: 5
            )
            .padding(.vertical, 2)

            Text(footerDetail(for: phase))
                .font(.system(.caption2, design: .rounded))
                .foregroundStyle(StandPulsePalette.secondaryText)
                .lineLimit(1)

            Spacer(minLength: 4)

            HStack(spacing: 14) {
                primaryActionButton(for: phase)

                if phase == .sitting && engine.settings.quickTestMode {
                    Button {
                        engine.triggerReminderNow()
                    } label: {
                        VStack(spacing: 3) {
                            Circle()
                                .fill(StandPulsePalette.buttonSurface)
                                .frame(width: 44, height: 44)
                                .overlay {
                                    Image(systemName: "bell.badge.fill")
                                        .font(.system(size: 16, weight: .semibold))
                                        .foregroundStyle(StandPulsePalette.amber)
                                }
                            Text("Remind")
                                .font(.system(size: 10, design: .rounded))
                                .foregroundStyle(StandPulsePalette.secondaryText)
                        }
                    }
                    .buttonStyle(.plain)
                }

                Button(action: onOpenSettings) {
                    VStack(spacing: 3) {
                        Circle()
                            .fill(StandPulsePalette.buttonSurface)
                            .frame(width: 44, height: 44)
                            .overlay {
                                Image(systemName: "gearshape.fill")
                                    .font(.system(size: 17, weight: .semibold))
                                    .foregroundStyle(.white)
                            }
                        Text("Settings")
                            .font(.system(size: 10, design: .rounded))
                            .foregroundStyle(StandPulsePalette.secondaryText)
                    }
                }
                .buttonStyle(.plain)
            }
            .frame(maxWidth: .infinity)
        }
        .padding(.horizontal, 10)
        .padding(.top, 2)
        .padding(.bottom, 6)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(StandPulsePalette.oledBlack)
    }

    @ViewBuilder
    private func primaryActionButton(for phase: TimerPhase) -> some View {
        switch phase {
        case .sitting:
            Button {
                engine.pause()
            } label: {
                VStack(spacing: 3) {
                    Circle()
                        .fill(StandPulsePalette.buttonSurface)
                        .frame(width: 44, height: 44)
                        .overlay {
                            Image(systemName: "pause.fill")
                                .font(.system(size: 16, weight: .bold))
                                .foregroundStyle(.white)
                        }
                    Text("Pause")
                        .font(.system(size: 10, design: .rounded))
                        .foregroundStyle(StandPulsePalette.secondaryText)
                }
            }
            .buttonStyle(.plain)

        case .paused:
            Button {
                engine.resume()
            } label: {
                VStack(spacing: 3) {
                    Circle()
                        .fill(StandPulsePalette.mint.opacity(0.22))
                        .frame(width: 44, height: 44)
                        .overlay {
                            Image(systemName: "play.fill")
                                .font(.system(size: 16, weight: .bold))
                                .foregroundStyle(StandPulsePalette.mint)
                        }
                    Text("Resume")
                        .font(.system(size: 10, design: .rounded))
                        .foregroundStyle(StandPulsePalette.mint)
                }
            }
            .buttonStyle(.plain)

        case .idle, .quietHours:
            Button {
                if phase == .quietHours {
                    engine.startStanding(trigger: .manual)
                } else {
                    engine.startSession()
                }
            } label: {
                VStack(spacing: 3) {
                    Circle()
                        .fill(StandPulsePalette.mint.opacity(0.22))
                        .frame(width: 44, height: 44)
                        .overlay {
                            Image(systemName: phase == .quietHours ? "figure.stand" : "play.fill")
                                .font(.system(size: 16, weight: .bold))
                                .foregroundStyle(StandPulsePalette.mint)
                        }
                    Text(phase == .quietHours ? "Stand" : "Start")
                        .font(.system(size: 10, design: .rounded))
                        .foregroundStyle(StandPulsePalette.mint)
                }
            }
            .buttonStyle(.plain)

        default:
            EmptyView()
        }
    }

    private func headerSubtitle(for phase: TimerPhase) -> String {
        switch phase {
        case .sitting: return "Next stand"
        case .paused: return "Session paused"
        case .quietHours: return "Quiet hours"
        case .idle: return "Ready to start"
        default: return "Next stand"
        }
    }

    private func footerDetail(for phase: TimerPhase) -> String {
        switch phase {
        case .sitting:
            if let end = engine.snapshot.phaseEndDate {
                return "Until \(TimeFormatter.clockTime(from: end))"
            }
            return "Active · \(engine.settings.activeHoursFormatted)"
        case .paused:
            return "Tap Resume to continue"
        case .quietHours:
            if let nextStart = engine.snapshot.phaseEndDate {
                return "Resumes at \(TimeFormatter.clockTime(from: nextStart))"
            }
            return engine.settings.activeHoursFormatted
        case .idle:
            return "Interval: \(engine.settings.sitIntervalFormatted)"
        default:
            return ""
        }
    }
}
