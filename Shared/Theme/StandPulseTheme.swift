import SwiftUI

public enum StandPulsePalette {
    public static let oledBlack = Color(red: 0.0, green: 0.0, blue: 0.0)
    public static let cardSurface = Color(red: 0.110, green: 0.110, blue: 0.118)     // #1C1C1E
    public static let buttonSurface = Color(red: 0.145, green: 0.149, blue: 0.157)   // #252628
    public static let divider = Color(red: 0.173, green: 0.173, blue: 0.180)         // #2C2C2E
    public static let trackGray = Color(red: 0.282, green: 0.282, blue: 0.290)       // #48484A
    public static let secondaryText = Color(red: 0.627, green: 0.627, blue: 0.647)   // #A0A0A5

    public static let mint = Color(red: 0.361, green: 0.902, blue: 0.784)            // #5CE6C8
    public static let mintBadge = Color(red: 0.235, green: 0.780, blue: 0.659)       // #3CC7A8
    public static let amber = Color(red: 0.941, green: 0.604, blue: 0.259)           // #F09A42
}

public enum TimeFormatter {
    public static func mmss(from seconds: TimeInterval) -> String {
        let clamped = max(0, Int(ceil(seconds)))
        let mins = clamped / 60
        let secs = clamped % 60
        return String(format: "%02d:%02d", mins, secs)
    }

    public static func compactMinutes(from seconds: TimeInterval) -> String {
        let mins = max(0, Int(ceil(seconds / 60.0)))
        if seconds > 0 && seconds < 60 {
            return "\(Int(ceil(seconds))) sec"
        }
        return "\(mins) min"
    }

    public static func clockTime(from date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: date)
    }
}

/// 3-segment pill progress bar matching Screens 1, 3, and 6 in the design mockup.
public struct SegmentedProgressBar: View {
    public let progress: Double
    public let fillColor: Color
    public let segments: Int
    public let height: CGFloat

    public init(
        progress: Double,
        fillColor: Color,
        segments: Int = 3,
        height: CGFloat = 5
    ) {
        self.progress = min(max(progress, 0), 1)
        self.fillColor = fillColor
        self.segments = max(1, segments)
        self.height = height
    }

    public var body: some View {
        HStack(spacing: 4) {
            ForEach(0..<segments, id: \.self) { index in
                GeometryReader { geo in
                    let segSize = 1.0 / Double(segments)
                    let segStart = Double(index) * segSize
                    let localProgress = min(max((progress - segStart) / segSize, 0), 1)

                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(StandPulsePalette.trackGray)
                        Capsule()
                            .fill(fillColor)
                            .frame(width: geo.size.width * localProgress)
                    }
                }
                .frame(height: height)
            }
        }
        .frame(height: height)
    }
}

/// Thick circular countdown ring with rounded line caps matching Screen 4 in the design mockup.
public struct CircularCountdownRing: View {
    public let progress: Double
    public let ringColor: Color
    public let lineWidth: CGFloat

    public init(
        progress: Double,
        ringColor: Color = StandPulsePalette.mint,
        lineWidth: CGFloat = 8
    ) {
        self.progress = min(max(progress, 0), 1)
        self.ringColor = ringColor
        self.lineWidth = lineWidth
    }

    public var body: some View {
        ZStack {
            Circle()
                .stroke(
                    StandPulsePalette.buttonSurface,
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )

            Circle()
                .trim(from: 0, to: CGFloat(max(0.02, 1.0 - progress)))
                .stroke(
                    ringColor,
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .animation(.linear(duration: 0.35), value: progress)
        }
    }
}

/// 10-dot daily progress track matching Screen 6 in the design mockup.
public struct StandDotsRow: View {
    public let completed: Int
    public let goal: Int
    public let dotSize: CGFloat

    public init(completed: Int, goal: Int = 10, dotSize: CGFloat = 7) {
        self.completed = max(0, completed)
        self.goal = max(1, goal)
        self.dotSize = dotSize
    }

    public var body: some View {
        let displayDots = min(max(goal, 1), 10)
        let filledDots = Int(round(Double(min(completed, goal)) / Double(max(goal, 1)) * Double(displayDots)))

        HStack(spacing: 4) {
            ForEach(0..<displayDots, id: \.self) { index in
                Circle()
                    .fill(index < filledDots ? StandPulsePalette.mint : StandPulsePalette.trackGray)
                    .frame(width: dotSize, height: dotSize)
            }
        }
    }
}
