import SwiftUI

public struct StandingView: View {
    @ObservedObject var engine: StandPulseEngine

    public init(engine: StandPulseEngine) {
        self.engine = engine
    }

    public var body: some View {
        let remaining = engine.remainingSeconds()
        let progress = engine.progress()
        let trigger = engine.snapshot.standTrigger ?? .manual

        VStack(spacing: 4) {
            VStack(alignment: .leading, spacing: 1) {
                Text("Standing")
                    .font(.system(.caption, design: .rounded).weight(.semibold))
                    .foregroundStyle(StandPulsePalette.mint)

                HStack(spacing: 4) {
                    Image(systemName: trigger == .autoDetected ? "checkmark" : "hand.tap.fill")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(StandPulsePalette.mint)
                    Text(trigger.badgeText)
                        .font(.system(size: 11, design: .rounded))
                        .foregroundStyle(.white.opacity(0.9))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            ZStack {
                CircularCountdownRing(
                    progress: progress,
                    ringColor: StandPulsePalette.mint,
                    lineWidth: 7
                )
                .frame(width: 96, height: 96)

                VStack(spacing: 1) {
                    Text(TimeFormatter.mmss(from: remaining))
                        .font(.system(size: 23, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(.white)
                    Text("Alarm when\nfinished")
                        .font(.system(size: 9, design: .rounded))
                        .multilineTextAlignment(.center)
                        .foregroundStyle(StandPulsePalette.secondaryText)
                        .lineSpacing(-1)
                }
            }
            .padding(.vertical, 2)

            HStack(spacing: 22) {
                Button {
                    engine.addStandingMinutes(2)
                } label: {
                    VStack(spacing: 2) {
                        Circle()
                            .fill(StandPulsePalette.buttonSurface)
                            .frame(width: 34, height: 34)
                            .overlay {
                                Image(systemName: "plus")
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundStyle(.white)
                            }
                        Text(engine.settings.quickTestMode ? "+10 sec" : "+2 min")
                            .font(.system(size: 10, design: .rounded))
                            .foregroundStyle(StandPulsePalette.secondaryText)
                    }
                }
                .buttonStyle(.plain)

                Button {
                    engine.completeStandingEarly()
                } label: {
                    VStack(spacing: 2) {
                        Circle()
                            .fill(StandPulsePalette.buttonSurface)
                            .frame(width: 34, height: 34)
                            .overlay {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundStyle(.white)
                            }
                        Text("Done early")
                            .font(.system(size: 10, design: .rounded))
                            .foregroundStyle(StandPulsePalette.secondaryText)
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 10)
        .padding(.top, 2)
        .padding(.bottom, 4)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(StandPulsePalette.oledBlack)
    }
}
