import Foundation

/// Converts dates to stable calendar-day keys ("2026-10-06") in a given calendar and time zone.
enum DayKey {
    static func key(for date: Date, calendar: Calendar) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    /// Noon on the day a key names (noon keeps day arithmetic safe across daylight-saving changes).
    static func date(from key: String, calendar: Calendar) -> Date? {
        let pieces = key.split(separator: "-").compactMap { Int($0) }
        guard pieces.count == 3 else { return nil }
        var parts = DateComponents()
        parts.year = pieces[0]
        parts.month = pieces[1]
        parts.day = pieces[2]
        parts.hour = 12
        guard let date = calendar.date(from: parts), key == self.key(for: date, calendar: calendar) else { return nil }
        return date
    }

    static func key(daysBefore count: Int, date: Date, calendar: Calendar) -> String {
        let shifted = calendar.date(byAdding: .day, value: -count, to: date) ?? date
        return key(for: shifted, calendar: calendar)
    }
}

struct StreakSummary: Equatable, Sendable {
    /// Days in a row ending today, or ending yesterday when today has not been played yet.
    let current: Int
    /// Longest run of consecutive days ever.
    let best: Int
    /// Total distinct days played.
    let totalDays: Int
    let isActiveToday: Bool

    static let empty = StreakSummary(current: 0, best: 0, totalDays: 0, isActiveToday: false)
}

/// One cell of the recent-days strip in the Explorer Log.
struct DayActivity: Equatable, Identifiable, Sendable {
    let key: String
    /// Single-letter weekday, e.g. "M".
    let weekdayInitial: String
    let isActive: Bool
    let isToday: Bool

    var id: String { key }
}

enum StreakCalculator {
    static func summary(activeDays: Set<String>, today: Date, calendar: Calendar) -> StreakSummary {
        guard !activeDays.isEmpty else { return .empty }
        let todayKey = DayKey.key(for: today, calendar: calendar)
        let activeToday = activeDays.contains(todayKey)
        var current = 0
        let startOffset: Int? = activeToday ? 0 : (activeDays.contains(DayKey.key(daysBefore: 1, date: today, calendar: calendar)) ? 1 : nil)
        if let start = startOffset {
            var offset = start
            while activeDays.contains(DayKey.key(daysBefore: offset, date: today, calendar: calendar)) {
                current += 1
                offset += 1
            }
        }
        return StreakSummary(current: current, best: max(current, longestRun(activeDays: activeDays, calendar: calendar)),
                             totalDays: activeDays.count, isActiveToday: activeToday)
    }

    static func longestRun(activeDays: Set<String>, calendar: Calendar) -> Int {
        let dates = activeDays.compactMap { DayKey.date(from: $0, calendar: calendar) }.sorted()
        guard var previous = dates.first else { return 0 }
        var best = 1
        var run = 1
        for date in dates.dropFirst() {
            let gap = calendar.dateComponents([.day], from: previous, to: date).day ?? 0
            run = gap == 1 ? run + 1 : 1
            best = max(best, run)
            previous = date
        }
        return best
    }

    /// The last `count` days, oldest first, for the activity strip.
    static func recentDays(count: Int, activeDays: Set<String>, today: Date, calendar: Calendar) -> [DayActivity] {
        guard count > 0 else { return [] }
        return (0..<count).reversed().map { offset in
            let date = calendar.date(byAdding: .day, value: -offset, to: today) ?? today
            let key = DayKey.key(for: date, calendar: calendar)
            let weekday = calendar.component(.weekday, from: date)
            var symbolCalendar = calendar
            symbolCalendar.locale = AppLanguage.current.locale
            let symbols = symbolCalendar.veryShortStandaloneWeekdaySymbols
            let initial = symbols.indices.contains(weekday - 1) ? symbols[weekday - 1] : "?"
            return DayActivity(key: key, weekdayInitial: initial, isActive: activeDays.contains(key), isToday: offset == 0)
        }
    }

    /// A short cheer for the streak banner, or nil when nothing new happened.
    static func cheer(for summary: StreakSummary, name: String) -> String {
        switch summary.current {
        case ..<2: return String(localized: "You explored today, \(name)! Come back tomorrow to start a streak.")
        case 2: return String(localized: "2 days in a row! Great exploring, \(name)!")
        default: return String(localized: "\(summary.current) days in a row! Keep it up, \(name)!")
        }
    }
}
