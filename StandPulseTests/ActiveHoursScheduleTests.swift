import Foundation
import XCTest
@testable import StandPulse

final class ActiveHoursScheduleTests: XCTestCase {
    private var calendar: Calendar!

    override func setUp() {
        super.setUp()
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        calendar = cal
    }

    private func makeDate(year: Int, month: Int, day: Int, hour: Int, minute: Int) -> Date {
        var comps = DateComponents()
        comps.year = year
        comps.month = month
        comps.day = day
        comps.hour = hour
        comps.minute = minute
        comps.second = 0
        return calendar.date(from: comps)!
    }

    func testDaytimeWindowAndWeekdayFiltering() {
        var settings = StandPulseSettings.default
        settings.activeHoursEnabled = true
        settings.activeStartHour = 9
        settings.activeEndHour = 18
        settings.activeWeekdays = [2, 3, 4, 5, 6] // Mon-Fri

        // Monday Dec 7, 2026
        XCTAssertFalse(ActiveHoursSchedule.isWithinActiveHours(makeDate(year: 2026, month: 12, day: 7, hour: 8, minute: 59), settings: settings, calendar: calendar))
        XCTAssertTrue(ActiveHoursSchedule.isWithinActiveHours(makeDate(year: 2026, month: 12, day: 7, hour: 9, minute: 0), settings: settings, calendar: calendar))
        XCTAssertTrue(ActiveHoursSchedule.isWithinActiveHours(makeDate(year: 2026, month: 12, day: 7, hour: 17, minute: 59), settings: settings, calendar: calendar))
        XCTAssertFalse(ActiveHoursSchedule.isWithinActiveHours(makeDate(year: 2026, month: 12, day: 7, hour: 18, minute: 0), settings: settings, calendar: calendar))

        // Saturday Dec 5, 2026 at noon -> inactive
        XCTAssertFalse(ActiveHoursSchedule.isWithinActiveHours(makeDate(year: 2026, month: 12, day: 5, hour: 12, minute: 0), settings: settings, calendar: calendar))
    }

    func testOvernightWindow() {
        var settings = StandPulseSettings.default
        settings.activeHoursEnabled = true
        settings.activeStartHour = 22
        settings.activeEndHour = 6
        settings.activeWeekdays = [2] // Monday night into Tuesday early morning

        // Monday 11 PM -> active
        XCTAssertTrue(ActiveHoursSchedule.isWithinActiveHours(makeDate(year: 2026, month: 12, day: 7, hour: 23, minute: 0), settings: settings, calendar: calendar))
        // Tuesday 3 AM (started Monday night) -> active
        XCTAssertTrue(ActiveHoursSchedule.isWithinActiveHours(makeDate(year: 2026, month: 12, day: 8, hour: 3, minute: 0), settings: settings, calendar: calendar))
        // Tuesday 7 AM -> inactive
        XCTAssertFalse(ActiveHoursSchedule.isWithinActiveHours(makeDate(year: 2026, month: 12, day: 8, hour: 7, minute: 0), settings: settings, calendar: calendar))
    }

    func testNextActiveWindowStartSkipsWeekend() {
        let settings = StandPulseSettings.default // Mon-Fri 9 AM-6 PM
        // Friday Dec 4, 2026 at 7:00 PM -> next active start is Monday Dec 7 at 9:00 AM
        let fridayEvening = makeDate(year: 2026, month: 12, day: 4, hour: 19, minute: 0)
        let expectedMonday = makeDate(year: 2026, month: 12, day: 7, hour: 9, minute: 0)

        let nextStart = ActiveHoursSchedule.nextActiveWindowStart(after: fridayEvening, settings: settings, calendar: calendar)
        XCTAssertEqual(nextStart, expectedMonday)
    }
}
