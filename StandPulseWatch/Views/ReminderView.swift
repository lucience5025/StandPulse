import SwiftUI

public struct ReminderView: View {
    @ObservedObject var engine: StandPulseEngine
    @State private var pulse = false

    public init(engine: StandPulseEngine) {
        self.engine = engine
    }

    public var body: some View {
        VStack(spacing: 6) {
            HStack(spacing: 6) {
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(StandPulsePalette.mintBadge)
                    .frame(width: 22, height: 22)
                    .overlay {
                        Image(systemName: "figure.stand")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(.white)
                    }

                Text("StandPulse")
                    .font(.system(.caption, design: .rounded).weight(.semibold))
                    .foregroundStyle(.white)

                Spacer()
            }

            Image(systemName: "figure.stand")
                .font(.system(size: 28, weight: .semibold))
                .foregroundStyle(StandPulsePalette.amber)
                .padding(.top, 1)

            Text("Time to stand")
                .font(.system(.headline, design: .rounded).weight(.bold))
                .foregroundStyle(.white)

            Text("Take a \(breakLabel) break.")
                .font(.system(.caption2, design: .rounded))
                .foregroundStyle(.white.opacity(0.85))

            if engine.settings.autoDetectStandUp {
                HStack(spacing: 4) {
                    Image(systemName: "dot.radiowaves.left.and.right")
                        .font(.system(size: 11, weight: .semibold))
                        .opacity(pulse ? 1.0 : 0.45)
                        .animation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true), value: pulse)
                    Text("Detecting movement...")
                        .font(.system(size: 11, design: .rounded))
                }
                .foregroundStyle(StandPulsePalette.secondaryText)
                .onAppear { pulse = true }
                .onTapGesture {
                    if engine.settings.quickTestMode {
                        engine.simulateStandUpDetection()
                    }
                }
            }

            Spacer(minLength: 2)

            Button {
                engine.startStanding(trigger: .manual)
            } label: {
                Text("Start standing")
                    .font(.system(.footnote, design: .rounded).weight(.semibold))
                    .foregroundStyle(StandPulsePalette.mint)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 9)
                    .background(StandPulsePalette.buttonSurface)
                    .clipShape(Capsule())
            }
            .buttonStyle(.plain)

            if engine.canSnooze {
                Button {
                    engine.snooze()
                } label: {
                    Text("Snooze \(engine.settings.snoozeDurationFormatted)")
                        .font(.system(.footnote, design: .rounded).weight(.semibold))
                        .foregroundStyle(StandPulsePalette.amber)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .background(StandPulsePalette.buttonSurface)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 10)
        .padding(.top, 2)
        .padding(.bottom, 6)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            RadialGradient(
                colors: [StandPulsePalette.amber.opacity(0.14), StandPulsePalette.oledBlack],
                center: .top,
                startRadius: 4,
                endRadius: 110
            )
            .ignoresSafeArea()
        )
    }

    private var breakLabel: String {
        engine.settings.quickTestMode
            ? "\(Int(engine.settings.standDurationSeconds))-second"
            : "\(engine.settings.standDurationMinutes)-minute"
    }
}
