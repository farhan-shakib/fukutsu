import Foundation

/// The Islamic date, from the Umm al-Qura calendar built into macOS. That one is
/// calculated for Saudi Arabia, so `offset` moves it to match the local moon sighting.
struct Hijri: Equatable {
    var day: Int
    var month: Int
    var year: Int

    static let months = ["Muharram", "Safar", "Rabi al-Awwal", "Rabi al-Thani", "Jumada al-Awwal", "Jumada al-Thani",
                         "Rajab", "Shaban", "Ramadan", "Shawwal", "Dhu al-Qadah", "Dhu al-Hijjah"]

    init?(_ day: String, offset: Int) {
        guard let date = Day.date(Day.add(offset, to: day)) else { return nil }
        var calendar = Calendar(identifier: .islamicUmmAlQura)
        calendar.timeZone = .current
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        guard let y = c.year, let m = c.month, let d = c.day, (1...12).contains(m) else { return nil }
        (self.day, month, year) = (d, m, y)
    }

    var monthName: String { Self.months[month - 1] }
    var text: String { "\(day) \(monthName) \(year)" }

    /// The month or months that a run of days covers.
    static func range(from a: Hijri, to b: Hijri) -> String {
        if a.year != b.year { return "\(a.monthName) \(a.year) – \(b.monthName) \(b.year)" }
        return a.month == b.month ? "\(b.monthName) \(b.year)" : "\(a.monthName) – \(b.monthName) \(b.year)"
    }

    /// Sightings in South Asia usually fall a day after the Saudi calendar.
    static func usualOffset(_ zone: String = TimeZone.current.identifier) -> Int {
        ["Asia/Dhaka", "Asia/Kolkata", "Asia/Calcutta", "Asia/Karachi", "Asia/Colombo", "Asia/Kathmandu"].contains(zone) ? -1 : 0
    }
}

/// One year to draw, in either calendar. Days are counted as in `Day.serial`.
struct YearSpan {
    var title: String
    var second: String?
    var first: Int
    var last: Int
    var months: [(start: Int, label: String)]

    static func gregorian(_ year: Int, settings: AppSettings) -> YearSpan {
        let starts = (1...12).map { Day.serial("\(year)-\($0 < 10 ? "0" : "")\($0)-01") }
        var span = YearSpan(title: String(year), first: starts[0], last: Day.serial("\(year)-12-31"),
                            months: starts.enumerated().map { ($1, Day.calendar.shortMonthSymbols[$0]) })
        if let a = settings.hijri(Day.key(serial: span.first)), let b = settings.hijri(Day.key(serial: span.last)) {
            span.second = Hijri.range(from: a, to: b)
        }
        return span
    }

    static func hijri(_ year: Int, offset: Int) -> YearSpan? {
        var calendar = Calendar(identifier: .islamicUmmAlQura)
        calendar.timeZone = .current
        func start(_ y: Int, _ m: Int) -> Int? {
            calendar.date(from: DateComponents(year: y, month: m, day: 1, hour: 12)).map { Day.serial(Day.key($0)) - offset }
        }
        let starts = (1...12).compactMap { start(year, $0) }
        guard starts.count == 12, let next = start(year + 1, 1) else { return nil }
        let labels = ["Muh", "Saf", "Rab I", "Rab II", "Jum I", "Jum II", "Raj", "Sha", "Ram", "Shw", "Qad", "Hij"]
        let f = Date.FormatStyle.dateTime.month(.abbreviated).year()
        let ends = [starts[0], next - 1].compactMap { Day.date(Day.key(serial: $0))?.formatted(f) }
        return YearSpan(title: String(year), second: ends.joined(separator: " – "), first: starts[0], last: next - 1,
                        months: Array(zip(starts, labels)))
    }

    /// The year `back` years before the one holding `today`, in the main calendar.
    static func shown(_ settings: AppSettings, today: String, back: Int) -> YearSpan {
        if settings.mainIsHijri, let now = settings.hijri(today),
           var span = hijri(now.year - back, offset: settings.hijriOffset ?? Hijri.usualOffset()) {
            if settings.dates == .hijri { span.second = nil }
            return span
        }
        return gregorian((Int(today.prefix(4)) ?? 2026) - back, settings: settings)
    }
}
