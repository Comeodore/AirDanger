import Foundation

struct ThreatStatus: Equatable {
    enum Kind: Equatable {
        case launch
        case warning
        case allClear
        case quiet
    }

    let kind: Kind
    let latestAlert: ThreatAlert?
}

extension ThreatStatus {
    static let signalLifetime: TimeInterval = 30 * 60

    init(alerts: [ThreatAlert], now: Date) {
        let signals = alerts
            .filter { $0.effectiveVerdict != .nothing }
            .sorted { Self.isNewer($0, than: $1) }

        guard let latest = signals.first, now.timeIntervalSince(latest.ts) <= Self.signalLifetime else {
            self.init(kind: .quiet, latestAlert: signals.first)
            return
        }
        guard latest.effectiveVerdict != .clear else {
            self.init(kind: .allClear, latestAlert: latest)
            return
        }
        let hasLaunch = Attack.attacks(from: signals).first?.alerts.contains { $0.effectiveVerdict == .siren }
        self.init(kind: hasLaunch == true ? .launch : .warning, latestAlert: latest)
    }

    private static func isNewer(_ alert: ThreatAlert, than other: ThreatAlert) -> Bool {
        let isClear = alert.effectiveVerdict == .clear
        if alert.ts == other.ts, isClear != (other.effectiveVerdict == .clear) {
            return !isClear
        }
        return other.isOlder(than: alert)
    }
}
