import Foundation

public enum RemoteCommand: String, Codable, Sendable {
    case startSession
    case pause
    case resume
    case startStanding
    case snooze
    case addTwoMinutes
    case doneEarly
    case dismissComplete
    case simulateStandUp
    case resetSession
}

public struct SyncEnvelope: Codable, Equatable, Sendable {
    public var settings: StandPulseSettings?
    public var snapshot: TimerSnapshot?
    public var records: [StandSessionRecord]?
    public var command: RemoteCommand?
    public var sentAt: Date

    public init(
        settings: StandPulseSettings? = nil,
        snapshot: TimerSnapshot? = nil,
        records: [StandSessionRecord]? = nil,
        command: RemoteCommand? = nil,
        sentAt: Date = Date()
    ) {
        self.settings = settings
        self.snapshot = snapshot
        self.records = records
        self.command = command
        self.sentAt = sentAt
    }
}
