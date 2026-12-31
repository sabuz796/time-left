import Foundation

enum Scope: String, CaseIterable {
    case day, week, month, year, timer

    var name: String { rawValue.capitalized }

    var letter: String { String(rawValue.prefix(1)).uppercased() }
}

struct TimeProgress {
    let day: Double      // 0.0 – 1.0
    let week: Double     // 0.0 – 1.0
    let month: Double    // 0.0 – 1.0
    let year: Double     // 0.0 – 1.0

    func value(for scope: Scope) -> Double {
        switch scope {
        case .day: day
        case .week: week
        case .month: month
        case .year: year
        case .timer: 0 // timer progress is handled separately (elapsed fraction)
        }
    }
}

/// Days from the start of `calendar`'s week. 0 = the user's first day of the
/// week, 6 = the last. Apple's `.weekday` is locale-independent (1 = Sunday),
/// so the offset has to be taken against `firstWeekday` or the week starts on
/// the wrong day for everyone outside the Sunday-first locale.
func weekOffset(_ calendar: Calendar, date: Date) -> Int {
    let weekday = calendar.component(.weekday, from: date)
    return (weekday - calendar.firstWeekday + 7) % 7
}

/// Today from midnight to midnight. Not startOfDay + 1 day: where clocks jump at
/// midnight (Cairo, Santiago) the day starts at 01:00 but still ends at 00:00.
private func today(_ calendar: Calendar, _ now: Date) -> DateInterval {
    calendar.dateInterval(of: .day, for: now)
        ?? DateInterval(start: calendar.startOfDay(for: now), duration: 86_400)
}

func timeLeftLabel(for scope: Scope, now: Date = Date(), calendar: Calendar = .current) -> String {
    switch scope {
    case .day:
        let comps = calendar.dateComponents([.hour, .minute], from: now, to: today(calendar, now).end)
        return "\(comps.hour ?? 0)h \(comps.minute ?? 0)m left"
    case .week:
        return leftLabel(days: 6 - weekOffset(calendar, date: now))
    case .month:
        let daysInMonth = calendar.range(of: .day, in: .month, for: now)?.count ?? 30
        let dayOfMonth = calendar.component(.day, from: now)
        return leftLabel(days: daysInMonth - dayOfMonth)
    case .year:
        let daysInYear = calendar.range(of: .day, in: .year, for: now)?.count ?? 365
        let dayOfYear = calendar.ordinality(of: .day, in: .year, for: now) ?? 1
        return leftLabel(days: daysInYear - dayOfYear)
    case .timer:
        return "" // countdown label is built in the app from the timer end date
    }
}

private func leftLabel(days: Int) -> String {
    days == 1 ? "1 day left" : "\(days) days left"
}

func calculateProgress(now: Date = Date(), calendar: Calendar = .current) -> TimeProgress {
    // Day progress — real elapsed time over the real day length, so 23h/25h
    // clock-change days agree with the "h m left" label.
    let day = today(calendar, now)
    let dayProgress = now.timeIntervalSince(day.start) / day.duration

    // Week, month, year: whole days elapsed plus today's fraction, so all
    // four scopes move smoothly instead of jumping at midnight.
    let weekProgress = (Double(weekOffset(calendar, date: now)) + dayProgress) / 7.0

    let dayOfMonth = calendar.component(.day, from: now)
    let daysInMonth = calendar.range(of: .day, in: .month, for: now)?.count ?? 30
    let monthProgress = (Double(dayOfMonth - 1) + dayProgress) / Double(daysInMonth)

    let dayOfYear = calendar.ordinality(of: .day, in: .year, for: now) ?? 1
    let daysInYear = calendar.range(of: .day, in: .year, for: now)?.count ?? 365
    let yearProgress = (Double(dayOfYear - 1) + dayProgress) / Double(daysInYear)

    return TimeProgress(day: dayProgress, week: weekProgress, month: monthProgress, year: yearProgress)
}


/// Pure timer math — no state, no SwiftUI. The app keeps the @AppStorage
/// properties and delegates all logic here.
enum TimerLogic {
    /// The menu bar flashes "Done" for this long after the timer finishes,
    /// then the app auto-reverts to the normal display.
    static let flashSeconds: TimeInterval = 10

    static func isRunning(endRaw: Double, now: Date) -> Bool {
        endRaw > 0 && now < endDate(endRaw)
    }

    static func isExpired(endRaw: Double, now: Date) -> Bool {
        endRaw > 0 && now >= endDate(endRaw)
    }

    /// Seconds elapsed since the timer ended; 0 when no timer was ever set.
    static func sinceExpiry(endRaw: Double, now: Date) -> TimeInterval {
        endRaw > 0 ? now.timeIntervalSince(endDate(endRaw)) : 0
    }

    /// First `flashSeconds` after the timer finishes — menu bar flashes, then auto-reverts.
    static func flashActive(endRaw: Double, now: Date) -> Bool {
        let since = sinceExpiry(endRaw: endRaw, now: now)
        return endRaw > 0 && since >= 0 && since < flashSeconds
    }

    static func remaining(endRaw: Double, now: Date) -> TimeInterval {
        endRaw > 0 ? max(0, endDate(endRaw).timeIntervalSince(now)) : 0
    }

    static func elapsedFraction(endRaw: Double, durationMinutes: Int, now: Date) -> Double {
        guard endRaw > 0, durationMinutes > 0 else { return 0 }
        let total = Double(durationMinutes) * 60
        return min(1, max(0, 1 - endDate(endRaw).timeIntervalSince(now) / total))
    }

    /// "9:41" for sub-hour timers, "1:04:09" for an hour or more.
    static func countdownText(_ interval: TimeInterval) -> String {
        let total = Int(interval.rounded())
        let h = total / 3600, m = (total % 3600) / 60, s = total % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, s) : String(format: "%d:%02d", m, s)
    }

    private static func endDate(_ raw: Double) -> Date {
        Date(timeIntervalSince1970: raw)
    }
}
