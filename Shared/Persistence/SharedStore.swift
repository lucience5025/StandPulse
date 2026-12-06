import Foundation

public final class SharedStore {
    public static let appGroupIdentifier = "group.com.standpulse.shared"

    private enum Keys {
        static let settings = "standpulse.settings.v1"
        static let snapshot = "standpulse.snapshot.v1"
        static let records = "standpulse.records.v1"
    }

    private let defaults: UserDefaults
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    public init(suiteName: String? = SharedStore.appGroupIdentifier) {
        if let suiteName, let grouped = UserDefaults(suiteName: suiteName) {
            self.defaults = grouped
        } else {
            self.defaults = .standard
        }

        let enc = JSONEncoder()
        enc.dateEncodingStrategy = .iso8601
        self.encoder = enc

        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .iso8601
        self.decoder = dec
    }

    public init(userDefaults: UserDefaults) {
        self.defaults = userDefaults
        let enc = JSONEncoder()
        enc.dateEncodingStrategy = .iso8601
        self.encoder = enc

        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .iso8601
        self.decoder = dec
    }

    public func loadSettings() -> StandPulseSettings {
        guard let data = defaults.data(forKey: Keys.settings),
              let decoded = try? decoder.decode(StandPulseSettings.self, from: data) else {
            return .default
        }
        return decoded
    }

    public func saveSettings(_ settings: StandPulseSettings) {
        if let data = try? encoder.encode(settings) {
            defaults.set(data, forKey: Keys.settings)
        }
    }

    public func loadSnapshot(defaultSettings: StandPulseSettings = .default) -> TimerSnapshot {
        guard let data = defaults.data(forKey: Keys.snapshot),
              let decoded = try? decoder.decode(TimerSnapshot.self, from: data) else {
            return TimerSnapshot.initial(settings: defaultSettings)
        }
        return decoded
    }

    public func saveSnapshot(_ snapshot: TimerSnapshot) {
        if let data = try? encoder.encode(snapshot) {
            defaults.set(data, forKey: Keys.snapshot)
        }
    }

    public func loadRecords() -> [StandSessionRecord] {
        guard let data = defaults.data(forKey: Keys.records),
              let decoded = try? decoder.decode([StandSessionRecord].self, from: data) else {
            return []
        }
        return decoded
    }

    public func saveRecords(_ records: [StandSessionRecord], now: Date = Date(), calendar: Calendar = .current) {
        let cutoff = calendar.date(byAdding: .day, value: -90, to: now) ?? now.addingTimeInterval(-90 * 86_400)
        let pruned = records
            .filter { $0.completedAt >= cutoff }
            .sorted { $0.completedAt > $1.completedAt }
        if let data = try? encoder.encode(pruned) {
            defaults.set(data, forKey: Keys.records)
        }
    }

    public func makeDailySummary(now: Date = Date(), calendar: Calendar = .current) -> DailyProgressSummary {
        let settings = loadSettings()
        let records = loadRecords()
        return StreakCalculator.makeSummary(
            records: records,
            dailyGoal: settings.dailyStandGoal,
            now: now,
            calendar: calendar
        )
    }

    public func clearAll() {
        defaults.removeObject(forKey: Keys.settings)
        defaults.removeObject(forKey: Keys.snapshot)
        defaults.removeObject(forKey: Keys.records)
    }
}
