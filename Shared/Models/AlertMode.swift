import Foundation

public enum AlertMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case vibration
    case sound
    case both

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .vibration: return "Vibration"
        case .sound: return "Sound"
        case .both: return "Both"
        }
    }

    public var symbolName: String {
        switch self {
        case .vibration: return "iphone.radiowaves.left.and.right"
        case .sound: return "speaker.wave.2.fill"
        case .both: return "bell.and.waves.left.and.right.fill"
        }
    }

    public var includesHaptic: Bool {
        self == .vibration || self == .both
    }

    public var includesSound: Bool {
        self == .sound || self == .both
    }
}
