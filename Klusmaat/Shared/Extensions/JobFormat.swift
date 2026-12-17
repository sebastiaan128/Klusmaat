import Foundation

enum JobFormat {
    static let locale = Locale(identifier: "nl_NL")

    static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = locale
        calendar.timeZone = TimeZone(identifier: "Europe/Amsterdam") ?? .current
        calendar.firstWeekday = 2
        return calendar
    }()

    static func price(_ amount: Double) -> String? {
        guard amount > 0 else { return nil }
        let whole = amount.rounded() == amount
        let number = amount.formatted(.number.locale(locale)
            .precision(.fractionLength(whole ? 0 : 2)).grouping(.automatic))
        return "€ \(number)"
    }

    static func listPrice(_ job: Job, isOwn: Bool) -> String? {
        guard let price = price(job.price) else { return nil }
        return isOwn ? price : "Verdien \(price)"
    }

    static func distance(_ km: Double?) -> String? {
        guard let km else { return nil }
        if km < 1 { return "\(Int((km * 1000).rounded())) m" }
        return "\(km.formatted(.number.locale(locale).precision(.fractionLength(1)))) km"
    }

    static func shortDate(_ date: Date) -> String {
        let text = date.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated)
            .locale(locale))
        return text.prefix(1).uppercased() + text.dropFirst()
    }

    static func mediumDate(_ date: Date) -> String {
        date.formatted(.dateTime.day().month(.abbreviated).year().locale(locale))
    }

    static func longDate(_ date: Date) -> String {
        date.formatted(.dateTime.day().month(.wide).year().locale(locale))
    }

    static func postedAgo(_ date: Date?, now: Date = .now) -> String {
        guard let date else { return "" }
        if now.timeIntervalSince(date) < 60 { return "zojuist" }
        let formatter = RelativeDateTimeFormatter()
        formatter.locale = locale
        return formatter.localizedString(for: date, relativeTo: now)
    }

    static func fullName(first: String, prefix: String, last: String) -> String {
        [first, prefix, last].filter { !$0.isEmpty }.joined(separator: " ")
    }
}
