import Foundation

/// Not the calendar of the Mac: a date of a feed means the same everywhere.
private let gregorian = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = .gmt
    return calendar
}()

extension Date {
    /// The date in a text such as `2026-12-18T10:00:00.250+01:00`. Some feeds leave out the seconds, the time zone or the whole time.
    /// Without a time zone it is GMT.
    init?(rfc3339 text: String) {
        let pattern = #/
            (?<year>[0-9]{4}) - (?<month>[0-9]{2}) - (?<day>[0-9]{2})
            (?:
                [Tt\ ] (?<hour>[0-9]{2}) : (?<minute>[0-9]{2}) (?: : (?<second>[0-9]{2}) (?<fraction>\.[0-9]+)? )?
                (?: [Zz] | (?<sign>[+\-]) (?<zoneHour>[0-9]{2}) :? (?<zoneMinute>[0-9]{2}) )?
            )?
            /#
        guard let match = text.trimmingCharacters(in: .whitespacesAndNewlines).wholeMatch(of: pattern) else { return nil }

        func number(_ digits: Substring?) -> Int { digits.flatMap { Int($0) } ?? 0 }
        let components = DateComponents(
            year: number(match.year), month: number(match.month), day: number(match.day),
            hour: number(match.hour), minute: number(match.minute), second: number(match.second)
        )
        // Without this check, February 31 would be a day in March.
        guard components.isValidDate(in: gregorian), let date = gregorian.date(from: components) else { return nil }

        let fraction = match.fraction.flatMap { Double("0\($0)") } ?? 0
        let offset = Double(number(match.zoneHour) * 3600 + number(match.zoneMinute) * 60)
        self = date + fraction + (match.sign == "-" ? offset : -offset)
    }
}
