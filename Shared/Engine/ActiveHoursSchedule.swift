import Foundation

public enum ActiveHoursSchedule {
    public static func isWithinActiveHours(
        _ date: Date,
        settings: StandPulseSettings,
        calendar: Calendar = .current
    ) -> Bool {
        guard settings.activeHoursEnabled else { return true }

        let comps = calendar.dateComponents([.weekday, .hour, .minute], from: date)
        guard let weekday = comps.weekday,
              let hour = comps.hour,
              let minute = comps.minute else {
            return true
        }

        let currentMinutes = hour * 60 + minute
        let startMinutes = settings.activeStartHour * 60 + settings.activeStartMinute
        let endMinutes = settings.activeEndHour * 60 + settings.activeEndMinute

        if startMinutes == endMinutes {
            return settings.activeWeekdays.contains(weekday)
        } else if startMinutes < endMinutes {
            return settings.activeWeekdays.contains(weekday)
                && currentMinutes >= startMinutes
                && currentMinutes < endMinutes
        } else {
            // Overnight window: e.g. 10 PM -> 6 AM
            if currentMinutes >= startMinutes {
                return settings.activeWeekdays.contains(weekday)
            } else if currentMinutes < endMinutes {
                let yesterdayWeekday = previousWeekday(from: weekday)
                return settings.activeWeekdays.contains(yesterdayWeekday)
            } else {
                return false
            }
        }
    }

    public static func nextActiveWindowStart(
        after date: Date,
        settings: StandPulseSettings,
        calendar: Calendar = .current
    ) -> Date? {
        guard settings.activeHoursEnabled else { return nil }
        guard !settings.activeWeekdays.isEmpty else { return nil }

        let startOfToday = calendar.startOfDay(for: date)
        for dayOffset in 0...14 {
            guard let candidateDay = calendar.date(byAdding: .day, value: dayOffset, to: startOfToday) else {
                continue
            }
            let weekday = calendar.component(.weekday, from: candidateDay)
            guard settings.activeWeekdays.contains(weekday) else { continue }

            var targetComps = calendar.dateComponents([.year, .month, .day], from: candidateDay)
            targetComps.hour = settings.activeStartHour
            targetComps.minute = settings.activeStartMinute
            targetComps.second = 0

            if let candidateStart = calendar.date(from: targetComps), candidateStart > date {
                return candidateStart
            }
        }
        return nil
    }

    private static func previousWeekday(from weekday: Int) -> Int {
        weekday == 1 ? 7 : weekday - 1
    }
}
