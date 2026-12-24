import Foundation

/// Reads the dates of a feed. Making the patterns takes far longer than using them, so one `DateReader` reads all the dates of a feed.
struct DateReader {
    /// "Fri, 18 Dec 2026", the form of mail (RFC 822). The day of the week doesn't count, because some feeds have the wrong one.
    private let mailDay = /(?:[a-z]+,?\s*)?([0-9]{1,2})\s+([a-z]{3})[a-z]*\s+([0-9]{4}|[0-9]{2})/
    /// "2026-12-18", the form of ISO 8601.
    private let isoDay = /([0-9]{4})-([0-9]{2})-([0-9]{2})/
    /// What can follow the day in both: " 10:00:00 gmt", " 10:00 +0000", "t10:00z" or "t10:00:00.250+01:00".
    private let timeAndZone = /(?:t|\s+)([0-9]{1,2}):([0-9]{2})(?::([0-9]{2}(?:\.[0-9]+)?))?\s*([a-z]+|[+-][0-9]{2}:?[0-9]{2})?/

    private let calendar: Calendar

    init() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        self.calendar = calendar
    }

    /// Nil when the text has another form, and for a day that doesn't exist.
    func date(in text: String) -> Date? {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        if let day = text.prefixMatch(of: mailDay) {
            guard let month = months.firstIndex(of: day.2), let year = Int(day.3) else { return nil }
            let century = year < 50 ? 2000 : year < 100 ? 1900 : 0   // As RFC 5322 reads the two digits
            return date(year: century + year, month: month + 1, day: Int(day.1), rest: text[day.range.upperBound...])
        }
        if let day = text.prefixMatch(of: isoDay) {
            return date(year: Int(day.1), month: Int(day.2), day: Int(day.3), rest: text[day.range.upperBound...])
        }
        return nil
    }

    /// `rest` is all that follows the day. Nothing is midnight, and no zone is GMT.
    private func date(year: Int?, month: Int?, day: Int?, rest: Substring) -> Date? {
        var parts = DateComponents(calendar: calendar, year: year, month: month, day: day)
        var seconds = 0.0

        if !rest.isEmpty {
            guard let time = rest.wholeMatch(of: timeAndZone) else { return nil }
            parts.hour = Int(time.1)
            parts.minute = Int(time.2)
            seconds = (time.3.flatMap { Double($0) } ?? 0) - (time.4.map(secondsFromGMT) ?? 0)
        }

        guard parts.isValidDate else { return nil }
        return parts.date.map { $0 + seconds }
    }
}

private let months: [Substring] = ["jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "oct", "nov", "dec"]

private let hoursFromGMT: [Substring: Double] = [
    "est": -5, "edt": -4, "cst": -6, "cdt": -5, "mst": -7, "mdt": -6, "pst": -8, "pdt": -7, "akst": -9, "akdt": -8, "hst": -10,
    "bst": 1, "west": 1, "cet": 1, "cest": 2, "eet": 2, "eest": 3, "msk": 3, "ist": 5.5, "hkt": 8, "sgt": 8, "jst": 9, "kst": 9,
    "aest": 10, "aedt": 11, "nzst": 12, "nzdt": 13,
]

/// For a zone such as "+0530", "-08:00" or "pst". Any other name counts as GMT, as RFC 5322 says.
private func secondsFromGMT(_ zone: Substring) -> Double {
    if let number = Int(zone.replacing(":", with: "")) { return Double(number / 100 * 60 + number % 100) * 60 }
    return (hoursFromGMT[zone] ?? 0) * 3600
}
