import Foundation

enum KyivTime {
    static let locale = AppLanguage.current.locale
    static let zone = TimeZone(identifier: "Europe/Kyiv") ?? .current

    static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = locale
        calendar.timeZone = zone
        return calendar
    }()

    private static let relative: RelativeDateTimeFormatter = {
        let formatter = RelativeDateTimeFormatter()
        formatter.locale = locale
        formatter.unitsStyle = .short
        return formatter
    }()

    private static func formatter(_ format: String) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.timeZone = zone
        formatter.dateFormat = format
        return formatter
    }

    private static func durationFormatter(_ style: DateComponentsFormatter.UnitsStyle) -> DateComponentsFormatter {
        let formatter = DateComponentsFormatter()
        formatter.calendar = calendar
        formatter.allowedUnits = [.hour, .minute]
        formatter.unitsStyle = style
        return formatter
    }

    private static let briefDuration = durationFormatter(.brief)
    private static let fullDuration = durationFormatter(.full)

    private static let clock = formatter("HH:mm")
    private static let dayOfMonth = formatter("d MMMM")
    private static let dayWithWeekday = formatter("EEEE, d MMMM")
    private static let dayWithYear = formatter("d MMMM yyyy")

    static func time(of date: Date) -> String {
        clock.string(from: date)
    }

    static func duration(from start: Date, to end: Date) -> String {
        briefDuration.string(from: clockInterval(from: start, to: end)) ?? ""
    }

    static func spokenDuration(from start: Date, to end: Date) -> String {
        fullDuration.string(from: clockInterval(from: start, to: end)) ?? ""
    }

    /// Whole minutes between the two clock times, so a duration agrees with the times next to it.
    private static func clockInterval(from start: Date, to end: Date) -> TimeInterval {
        func minute(_ date: Date) -> TimeInterval { (date.timeIntervalSince1970 / 60).rounded(.down) }
        return (minute(end) - minute(start)) * 60
    }

    private static func capitalizingFirstLetter(_ text: String) -> String {
        text.prefix(1).uppercased(with: locale) + text.dropFirst()
    }

    private static func isSameYear(_ date: Date, _ other: Date) -> Bool {
        calendar.isDate(date, equalTo: other, toGranularity: .year)
    }

    static func moment(of date: Date, now: Date = .now) -> String {
        let time = time(of: date)
        let day = day(of: date)
        let today = self.day(of: now)
        if day == today {
            return time
        }
        if day == calendar.date(byAdding: .day, value: -1, to: today) {
            return tr("вчора о \(time)")
        }
        let dayName = (isSameYear(day, today) ? dayOfMonth : dayWithYear).string(from: day)
        return tr("\(dayName) о \(time)")
    }

    static func rowLabel(for date: Date, now: Date = .now) -> String {
        let age = now.timeIntervalSince(date)
        if age < 60 {
            return tr("щойно")
        }
        if age < 3600 {
            return relative.localizedString(for: date, relativeTo: now)
        }
        return time(of: date)
    }

    static func day(of date: Date) -> Date {
        calendar.startOfDay(for: date)
    }

    static func sectionTitle(for day: Date, now: Date = .now) -> String {
        let today = calendar.startOfDay(for: now)
        if day == today {
            return tr("Сьогодні")
        }
        if day == calendar.date(byAdding: .day, value: -1, to: today) {
            return tr("Вчора")
        }
        let daysBack = calendar.dateComponents([.day], from: day, to: today).day ?? 0
        if daysBack < 7 {
            return capitalizingFirstLetter(dayWithWeekday.string(from: day))
        }
        return (isSameYear(day, today) ? dayOfMonth : dayWithYear).string(from: day)
    }
}
