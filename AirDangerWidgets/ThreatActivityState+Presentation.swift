import Foundation

extension ThreatActivityAttributes.ContentState {
    var level: ActivityLevel {
        switch state {
        case "clear": .allClear
        case "ended": .ended
        default: severity == "inbound" ? .launch : .warning
        }
    }

    var displayText: String {
        let message = text.messageText
        return message.isEmpty ? level.name : message
    }

    var summary: String {
        let signals = tr("\(count) сигналів")
        switch level {
        case .launch, .warning:
            let time = Self.kyivClock.string(from: startDate)
            return count == 1 ? tr("\(signals) · о \(time)") : tr("\(signals) · з \(time)")
        case .allClear:
            // The state has no time of the all clear: `lastAt` is still the last threat signal.
            return tr("Тривало \(minutes(of: Date.now.timeIntervalSince(startDate))) хв · \(signals)")
        case .ended:
            return tr("Без нових сигналів · тривало \(minutes(of: secondsOfSignals)) хв")
        }
    }

    private var startDate: Date {
        Date(timeIntervalSince1970: startedAt)
    }

    private var secondsOfSignals: TimeInterval {
        (lastAt ?? escalatedAt ?? startedAt) - startedAt
    }

    private func minutes(of seconds: TimeInterval) -> Int {
        max(1, Int(seconds / 60))
    }

    private static let kyivClock: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "uk_UA")
        formatter.timeZone = TimeZone(identifier: "Europe/Kyiv") ?? .current
        formatter.dateFormat = "HH:mm"
        return formatter
    }()
}
