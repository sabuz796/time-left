import Foundation

enum Scope: String, CaseIterable {
    case day, week, month, year, timer

    var name: String { rawValue.capitalized }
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

/// Whole days of the period already over, and how many days it has.
private func days(in scope: Scope, _ calendar: Calendar, _ now: Date) -> (over: Int, total: Int) {
    switch scope {
    case .week:
        (weekOffset(calendar, date: now), 7)
    case .month:
        (calendar.component(.day, from: now) - 1, calendar.range(of: .day, in: .month, for: now)?.count ?? 30)
    case .year:
        ((calendar.ordinality(of: .day, in: .year, for: now) ?? 1) - 1, calendar.range(of: .day, in: .year, for: now)?.count ?? 365)
    case .day, .timer: // the timer has its own math in Countdown
        (0, 1)
    }
}

func timeLeftLabel(for scope: Scope, now: Date, calendar: Calendar = .current) -> String {
    if scope == .day {
        let comps = calendar.dateComponents([.hour, .minute], from: now, to: today(calendar, now).end)
        return "\(comps.hour ?? 0)h \(comps.minute ?? 0)m left"
    }
    let days = days(in: scope, calendar, now)
    let left = days.total - days.over - 1
    return left == 1 ? "1 day left" : "\(left) days left"
}

/// How much of the period has passed, 0 to 1. Today counts by real elapsed time,
/// so 23h and 25h days are right and no scope jumps at midnight.
func progress(of scope: Scope, now: Date, calendar: Calendar = .current) -> Double {
    let today = today(calendar, now), days = days(in: scope, calendar, now)
    return (Double(days.over) + now.timeIntervalSince(today.start) / today.duration) / Double(days.total)
}

/// A countdown seen at one moment. The app saves `end` and `minutes`.
struct Countdown {
    /// How long the menu bar shows "Time's up" before it goes back to normal.
    static let flashSeconds: TimeInterval = 10

    /// The lengths on offer, in minutes.
    static let lengths = [5, 10, 15, 30, 60]

    let end: Double // seconds since 1970, 0 = no timer
    let minutes: Int
    let now: Date

    private var length: TimeInterval { Double(min(max(minutes, 1), 60)) * 60 }
    /// Never more than the whole length, so damaged saved values can't crash `text`.
    private var left: TimeInterval { min(length, end - now.timeIntervalSince1970) }

    /// More time left than it started with: the Mac's clock was moved back, or
    /// the saved end is damaged.
    var isImpossible: Bool { end - now.timeIntervalSince1970 > length + 1 }

    var isRunning: Bool { end > 0 && left > 0 }
    var isExpired: Bool { end > 0 && left <= 0 }
    var isFlashing: Bool { isExpired && -left < Self.flashSeconds }

    var elapsedFraction: Double {
        guard end > 0 else { return 0 }
        return min(1, max(0, 1 - left / length))
    }

    /// Time left: "9:41", or "1:00:00" for a full hour.
    var text: String {
        let total = Int(max(0, left).rounded())
        let h = total / 3600, m = (total % 3600) / 60, s = total % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, s) : String(format: "%d:%02d", m, s)
    }
}
