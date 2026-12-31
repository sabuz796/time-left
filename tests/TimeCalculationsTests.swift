import Foundation

// Self-check for the calendar + timer math. No test framework, no dependency.
// Build and run: scripts/test.sh

@main
struct Tests {
    static var failures = 0

    static func check<T: Equatable>(_ label: String, _ actual: T, _ expected: T) {
        if actual != expected {
            print("FAIL \(label): got \(actual), want \(expected)")
            failures += 1
        }
    }

    static func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 0) -> Date {
        var c = DateComponents()
        c.year = y; c.month = m; c.day = d; c.hour = h
        var g = Calendar(identifier: .gregorian)
        g.timeZone = TimeZone(identifier: "UTC")!
        return g.date(from: c)!
    }

    static func main() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC")!

        // Week offsets must respect the user's firstWeekday.
        // 2026-10-11 is a Sunday.
        let sunday = date(2026, 10, 11)
        let monday = date(2026, 10, 12)
        let saturday = date(2026, 10, 17)

        cal.firstWeekday = 1 // Sunday-first (US)
        check("offset: Sunday is day 0", weekOffset(cal, date: sunday), 0)
        check("offset: Saturday is day 6", weekOffset(cal, date: saturday), 6)
        check("offset: Monday is day 1", weekOffset(cal, date: monday), 1)
        check("week progress: first day starts at 0", progress(of: .week, now: sunday, calendar: cal), 0.0)
        check("week progress: first day ends below 1/7",
              progress(of: .week, now: date(2026, 10, 11, 23), calendar: cal) < 1.0 / 7.0, true)
        // Last day of the week should be nearly elapsed, not stuck at 6/7.
        check("week progress: last day ends at 1",
              progress(of: .week, now: date(2026, 10, 17, 23), calendar: cal) > 0.99, true)
        check("week label: Sunday has 6 days left",
              timeLeftLabel(for: .week, now: sunday, calendar: cal), "6 days left")
        check("week label: Saturday has 0 days left",
              timeLeftLabel(for: .week, now: saturday, calendar: cal), "0 days left")
        check("week label: singular form",
              timeLeftLabel(for: .week, now: date(2026, 10, 16), calendar: cal), "1 day left")

        cal.firstWeekday = 2 // Monday-first (most of Europe)
        check("offset: Monday is day 0", weekOffset(cal, date: monday), 0)
        check("offset: Sunday is day 6", weekOffset(cal, date: sunday), 6)
        check("week progress: first day starts at 0", progress(of: .week, now: monday, calendar: cal), 0.0)
        check("week label: Monday has 6 days left",
              timeLeftLabel(for: .week, now: monday, calendar: cal), "6 days left")
        check("week label: Sunday has 0 days left",
              timeLeftLabel(for: .week, now: sunday, calendar: cal), "0 days left")

        check("day label: last hour of the day",
              timeLeftLabel(for: .day, now: date(2026, 10, 11, 23), calendar: cal), "1h 0m left")
        check("year label: Dec 31 has 0 days left",
              timeLeftLabel(for: .year, now: date(2026, 12, 31), calendar: cal), "0 days left")
        check("month label: Jan 1 has 30 days left",
              timeLeftLabel(for: .month, now: date(2026, 1, 1), calendar: cal), "30 days left")

        // Clock-change days are 23h / 25h long: progress must use real elapsed
        // time, matching the "h m left" label, not hour*60+minute / 1440.
        var ny = Calendar(identifier: .gregorian)
        ny.timeZone = TimeZone(identifier: "America/New_York")!
        let springForward3am = ny.date(from: DateComponents(year: 2026, month: 3, day: 8, hour: 3))!
        check("DST spring: 3 AM is 2h of a 23h day",
              abs(progress(of: .day, now: springForward3am, calendar: ny) - 2.0 / 23.0) < 1e-9, true)
        let fallBack3am = ny.date(from: DateComponents(year: 2026, month: 11, day: 1, hour: 3))!
        check("DST fall: 3 AM is 4h of a 25h day",
              abs(progress(of: .day, now: fallBack3am, calendar: ny) - 4.0 / 25.0) < 1e-9, true)

        // Cairo's clocks jump from midnight to 1 AM, so that day starts at 01:00.
        // It still ends at the next midnight, not at 01:00 the day after.
        var cairo = Calendar(identifier: .gregorian)
        cairo.timeZone = TimeZone(identifier: "Africa/Cairo")!
        let cairoLate = cairo.date(from: DateComponents(year: 2026, month: 4, day: 24, hour: 23, minute: 30))!
        check("DST at midnight: label ends at midnight",
              timeLeftLabel(for: .day, now: cairoLate, calendar: cairo), "0h 30m left")
        check("DST at midnight: 23:30 is 22.5h of a 23h day",
              abs(progress(of: .day, now: cairoLate, calendar: cairo) - 22.5 / 23.0) < 1e-9, true)

        // Month and year move through the day, like week, instead of jumping at midnight.
        let jan1Noon = date(2026, 1, 1, 12)
        check("month progress: Jan 1 noon is half a day in",
              abs(progress(of: .month, now: jan1Noon, calendar: cal) - 0.5 / 31.0) < 1e-9, true)
        check("year progress: Jan 1 noon is half a day in",
              abs(progress(of: .year, now: jan1Noon, calendar: cal) - 0.5 / 365.0) < 1e-9, true)

        // Leap years and month ends.
        check("leap year: Dec 31, 2028 is day 366",
              abs(progress(of: .year, now: date(2028, 12, 31, 12), calendar: cal) - 365.5 / 366.0) < 1e-9, true)
        check("leap year: Jan 1 has 365 days left",
              timeLeftLabel(for: .year, now: date(2028, 1, 1), calendar: cal), "365 days left")
        check("leap month: Feb 28 has 1 day left",
              timeLeftLabel(for: .month, now: date(2028, 2, 28), calendar: cal), "1 day left")
        check("month label: last day has 0 days left",
              timeLeftLabel(for: .month, now: date(2026, 4, 30, 23), calendar: cal), "0 days left")
        check("month progress: Feb 15 noon in a 28-day month",
              abs(progress(of: .month, now: date(2026, 2, 15, 12), calendar: cal) - 14.5 / 28.0) < 1e-9, true)

        // Damaged saved values or a clock moved back must not crash or run for days.
        for end in [Double.infinity, 1e300] {
            check("countdown: end \(end) is capped", Countdown(end: end, minutes: 5, now: Date()).text, "5:00")
        }
        check("countdown: silly length is capped", Countdown(end: 1e300, minutes: Int.max, now: Date()).text, "1:00:00")
        check("countdown: clock moved back is noticed",
              Countdown(end: 90_000, minutes: 5, now: Date(timeIntervalSince1970: 1_000)).isImpossible, true)
        check("countdown: a fresh timer is fine",
              Countdown(end: 1_300, minutes: 5, now: Date(timeIntervalSince1970: 1_000)).isImpossible, false)

        // Saved in the user's settings and shown in the panel: renaming a case loses their choice.
        check("scope: saved names", Scope.allCases.map(\.rawValue), ["day", "week", "month", "year", "timer"])
        check("scope: shown names", Scope.allCases.map(\.name), ["Day", "Week", "Month", "Year", "Timer"])

        let now = date(2026, 10, 11, 12)
        /// A 30-minute timer started at `now`, seen `after` seconds later.
        func timer(after: Double, minutes: Int = 30) -> Countdown {
            Countdown(end: now.timeIntervalSince1970 + 1800, minutes: minutes, now: now.addingTimeInterval(after))
        }
        let none = Countdown(end: 0, minutes: 5, now: now)
        check("elapsed: 15m into a 30m timer", timer(after: 900).elapsedFraction, 0.5)
        check("elapsed: past the end clamps to 1", timer(after: 3600).elapsedFraction, 1.0)
        check("elapsed: before the start clamps to 0", timer(after: -60).elapsedFraction, 0.0)
        check("elapsed: zero duration is safe", timer(after: 0, minutes: 0).elapsedFraction, 0.0)
        check("elapsed: no timer is safe", none.elapsedFraction, 0.0)
        // Why the app keeps the length the timer started with, not the selected one.
        check("wrong length empties the ring", timer(after: 900, minutes: 5).elapsedFraction, 0.0)

        check("countdown: under an hour", timer(after: 1800 - 541).text, "9:01")
        check("countdown: a full hour", timer(after: 1800 - 3600, minutes: 60).text, "1:00:00")
        check("countdown: past the end", timer(after: 1860).text, "0:00")
        check("countdown: no timer", none.text, "0:00")
        check("isRunning: before the end", timer(after: 0).isRunning, true)
        check("isRunning: after the end", timer(after: 1860).isRunning, false)
        check("isRunning: no timer", none.isRunning, false)
        check("isExpired: after the end", timer(after: 1860).isExpired, true)
        check("isExpired: no timer", none.isExpired, false)
        check("flash: active right after the end", timer(after: 1805).isFlashing, true)
        check("flash: inactive after the window", timer(after: 1811).isFlashing, false)
        check("flash: inactive while running", timer(after: 0).isFlashing, false)

        if failures == 0 {
            print("All checks passed.")
        } else {
            print("\(failures) check(s) failed.")
            exit(1)
        }
    }
}
