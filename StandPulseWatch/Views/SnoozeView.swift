import SwiftUI

public struct SnoozeView: View {
    @ObservedObject var engine: StandPulseEngine

    public init(engine: StandPulseEngine) {
        self.engine = engine
    }

    public var body: some View {
        let remaining = engine.remainingSeconds()
        let progress = engine.progress()

        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Snoozed")
                    .font(.system(.caption, design: .rounded).weight(.semibold))
                    .foregroundStyle(StandPulsePalette.amber)
                Spacer()
            }

            Text(TimeFormatter.mmss(from: remaining))
                .font(.system(size: 42, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(.white)
                .minimumScaleFactor(0.75)
                .lineLimit(1)

            SegmentedProgressBar(
                progress: progress,
                fillColor: StandPulsePalette.amber,
                segments: 3,
                height: 5
            )

            Text(statusLine)
                .font(.system(size: 11, design: .rounded))
                .foregroundStyle(StandPulsePalette.secondaryText)
                .lineLimit(1)
                .onTapGesture {
                    if engine.settings.quickTestMode {
                        engine.simulateStandUpDetection()
                    }
                }

            Spacer(minLength: 6)

            HStack(spacing: 8) {
                Button {
                    engine.startStanding(trigger: .manual)
                } label: {
                    Text("Stand now")
                        .font(.system(.footnote, design: .rounded).weight(.semibold))
                        .foregroundStyle(StandPulsePalette.mint)
                        .frame(maxWidth: .infinity)
                        .frame(height: 40)
                        .background(StandPulsePalette.buttonSurface)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)

                Button {
                    engine.pause()
                } label: {
                    Circle()
                        .fill(StandPulsePalette.buttonSurface)
                        .frame(width: 40, height: 40)
                        .overlay {
                            Image(systemName: "pause.fill")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundStyle(.white)
                        }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 10)
        .padding(.top, 2)
        .padding(.bottom, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(StandPulsePalette.oledBlack)
    }

    private var statusLine: String {
        let detectText = engine.settings.autoDetectStandUp ? "Detecting movement" : "Tap Stand now"
        return "\(engine.snoozeProgressTitle) · \(detectText)"
    }
}
