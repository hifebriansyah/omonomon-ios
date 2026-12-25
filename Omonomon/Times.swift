import Foundation

/// Milliseconds since 1970, as the website counts.
typealias Millis = Int64

func now() -> Millis { Millis(Date.now.timeIntervalSince1970 * 1000) }

/// Times and days like on the website (app/lib/time.ts). `zone`, `locale` and `today` are there for the tests.
struct Times {
    let lang: Lang
    var zone = TimeZone.current
    var clock = Locale.current // its hours: 12 or 24
    var today = now()

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        return calendar
    }

    private func date(_ t: Millis) -> Date { Date(timeIntervalSince1970: Double(t) / 1000) }

    private func format(_ t: Millis, _ pattern: String) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: lang == .id ? "id_ID" : "en_US_POSIX")
        formatter.calendar = calendar
        formatter.timeZone = zone
        formatter.dateFormat = pattern
        return formatter.string(from: date(t))
    }

    func sameDay(_ a: Millis, _ b: Millis) -> Bool { calendar.isDate(date(a), inSameDayAs: date(b)) }

    func time(_ t: Millis) -> String {
        let is24 = [.zeroToTwentyThree, .oneToTwentyFour].contains(clock.hourCycle)
        return format(t, lang == .id ? "HH.mm" : is24 ? "HH:mm" : "h:mm a")
    }

    /// Today, Yesterday, a weekday in the last week, or the date.
    func dayLabel(_ t: Millis) -> String {
        let ago = calendar.dateComponents([.day], from: calendar.startOfDay(for: date(t)), to: calendar.startOfDay(for: date(today))).day ?? 0
        if ago == 0 { return lang == .id ? "Hari ini" : "Today" }
        if ago == 1 { return lang == .id ? "Kemarin" : "Yesterday" }
        if (2...6).contains(ago) { return format(t, "EEEE") }
        return format(t, calendar.component(.year, from: date(t)) == calendar.component(.year, from: date(today)) ? "d MMM" : "d MMM yyyy")
    }

    /// The time today, otherwise the day.
    func short(_ t: Millis) -> String { sameDay(t, today) ? time(t) : dayLabel(t) }
}

/// The time of day in Jakarta. It darkens the stage and is sent with a message, so that the ghost's mood fits the hour.
enum DayPart: String {
    case night, morning, day, evening

    init(at t: Millis) {
        switch (t / 3_600_000 + 7) % 24 {
        case 5...10: self = .morning
        case 11...17: self = .day
        case 18...20: self = .evening
        default: self = .night
        }
    }
}

/// A day of the calendar where the visitor is.
struct Day: Hashable {
    let date: Date

    init(_ date: Date = .now) { self.date = Calendar(identifier: .gregorian).startOfDay(for: date) }

    func plus(_ days: Int) -> Day { Day(Calendar(identifier: .gregorian).date(byAdding: .day, value: days, to: date)!) }

    /// 2026-12-25
    var text: String {
        let parts = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year!, parts.month!, parts.day!)
    }

    /// The number of the day since 1970.
    var number: Int { Int((date.timeIntervalSince1970 + Double(TimeZone.current.secondsFromGMT(for: date))) / 86_400) }
}
