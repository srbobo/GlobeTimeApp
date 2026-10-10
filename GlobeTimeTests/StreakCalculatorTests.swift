import XCTest
@testable import GlobeTime

final class StreakCalculatorTests: XCTestCase {
    /// New York, so the tests cross a real daylight-saving change (November 1, 2026).
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York") ?? .current
        return calendar
    }()

    private func date(_ key: String, hour: Int = 19) -> Date {
        let parts = key.split(separator: "-").compactMap { Int($0) }
        var components = DateComponents(year: parts[0], month: parts[1], day: parts[2], hour: hour)
        components.timeZone = calendar.timeZone
        guard let date = calendar.date(from: components) else { fatalError("bad date \(key)") }
        return date
    }

    func testDayKeysUseTheLocalCalendarDay() {
        XCTAssertEqual(DayKey.key(for: date("2026-10-06", hour: 23), calendar: calendar), "2026-10-06")
        XCTAssertEqual(DayKey.key(for: date("2026-10-06", hour: 0), calendar: calendar), "2026-10-06")
        XCTAssertEqual(DayKey.key(daysBefore: 1, date: date("2026-11-02"), calendar: calendar), "2026-11-01")
        XCTAssertEqual(DayKey.key(daysBefore: 2, date: date("2026-11-02"), calendar: calendar), "2026-10-31")
        XCTAssertEqual(DayKey.key(daysBefore: 6, date: date("2026-03-03"), calendar: calendar), "2026-02-25")
    }

    func testDayKeyParsing() {
        XCTAssertNotNil(DayKey.date(from: "2026-10-06", calendar: calendar))
        XCTAssertNil(DayKey.date(from: "2026-02-30", calendar: calendar), "not a real day")
        XCTAssertNil(DayKey.date(from: "garbage", calendar: calendar))
    }

    func testNoActivityMeansNoStreak() {
        XCTAssertEqual(StreakCalculator.summary(activeDays: [], today: date("2026-10-06"), calendar: calendar), .empty)
    }

    func testStreakCountsDaysInARowEndingToday() {
        let days: Set<String> = ["2026-10-04", "2026-10-05", "2026-10-06"]
        let summary = StreakCalculator.summary(activeDays: days, today: date("2026-10-06"), calendar: calendar)
        XCTAssertEqual(summary, StreakSummary(current: 3, best: 3, totalDays: 3, isActiveToday: true))
    }

    func testStreakStaysAliveUntilTheDayIsOver() {
        let days: Set<String> = ["2026-10-04", "2026-10-05"]
        let summary = StreakCalculator.summary(activeDays: days, today: date("2026-10-06"), calendar: calendar)
        XCTAssertEqual(summary.current, 2, "not played yet today, but yesterday counts")
        XCTAssertFalse(summary.isActiveToday)
    }

    func testMissingADayResetsTheStreakButKeepsTheBest() {
        let days: Set<String> = ["2026-09-01", "2026-09-02", "2026-09-03", "2026-09-04", "2026-10-03"]
        let summary = StreakCalculator.summary(activeDays: days, today: date("2026-10-06"), calendar: calendar)
        XCTAssertEqual(summary.current, 0)
        XCTAssertEqual(summary.best, 4)
        XCTAssertEqual(summary.totalDays, 5)
    }

    func testStreakSurvivesDaylightSavingChange() {
        let days: Set<String> = ["2026-10-30", "2026-10-31", "2026-11-01", "2026-11-02"]
        let summary = StreakCalculator.summary(activeDays: days, today: date("2026-11-02"), calendar: calendar)
        XCTAssertEqual(summary.current, 4)
        XCTAssertEqual(summary.best, 4)
        XCTAssertEqual(StreakCalculator.longestRun(activeDays: days, calendar: calendar), 4)
    }

    func testStreaksAcrossMonthAndYearBoundaries() {
        let days: Set<String> = ["2026-12-30", "2026-12-31", "2027-01-01"]
        XCTAssertEqual(StreakCalculator.summary(activeDays: days, today: date("2027-01-01"), calendar: calendar).current, 3)
    }

    func testRecentDaysStripEndsToday() {
        let strip = StreakCalculator.recentDays(count: 7, activeDays: ["2026-10-06", "2026-10-04"], today: date("2026-10-06"),
                                                calendar: calendar)
        XCTAssertEqual(strip.count, 7)
        XCTAssertEqual(strip.first?.key, "2026-09-30")
        XCTAssertEqual(strip.last?.key, "2026-10-06")
        XCTAssertEqual(strip.filter(\.isActive).map(\.key), ["2026-10-04", "2026-10-06"])
        XCTAssertEqual(strip.filter(\.isToday).map(\.key), ["2026-10-06"])
        XCTAssertEqual(strip.last?.weekdayInitial, "T", "October 6, 2026 is a Tuesday")
        XCTAssertTrue(StreakCalculator.recentDays(count: 0, activeDays: [], today: Date(), calendar: calendar).isEmpty)
    }

    func testCheersMentionTheExplorer() {
        let first = StreakSummary(current: 1, best: 1, totalDays: 1, isActiveToday: true)
        XCTAssertEqual(StreakCalculator.cheer(for: first, name: "Ava"),
                       "You explored today, Ava! Come back tomorrow to start a streak.")
        let two = StreakSummary(current: 2, best: 2, totalDays: 2, isActiveToday: true)
        XCTAssertEqual(StreakCalculator.cheer(for: two, name: "Ava"), "2 days in a row! Great exploring, Ava!")
        let five = StreakSummary(current: 5, best: 5, totalDays: 9, isActiveToday: true)
        XCTAssertEqual(StreakCalculator.cheer(for: five, name: "Leo"), "5 days in a row! Keep it up, Leo!")
    }
}
