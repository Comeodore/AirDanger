import Foundation

struct Attack: Equatable {
    private(set) var alerts: [ThreatAlert]

    var newest: ThreatAlert { alerts[0] }
    var oldest: ThreatAlert { alerts[alerts.count - 1] }

    var latestSignal: ThreatAlert? {
        alerts.first { $0.effectiveVerdict != .nothing }
    }

    var hasThreat: Bool {
        alerts.contains { [.warning, .siren].contains($0.effectiveVerdict) }
    }

    func isOngoing(at now: Date) -> Bool {
        guard let latestSignal, latestSignal.effectiveVerdict != .clear else { return false }
        return now.timeIntervalSince(latestSignal.ts) <= ThreatStatus.signalLifetime
    }

    static func attacks(from alerts: [ThreatAlert]) -> [Attack] {
        var attacks: [Attack] = []
        for alert in alerts.reversed() {
            if let last = attacks.last, last.continues(with: alert) {
                attacks[attacks.count - 1].alerts.insert(alert, at: 0)
            } else {
                attacks.append(Attack(alerts: [alert]))
            }
        }
        return attacks.reversed()
    }

    private func continues(with alert: ThreatAlert) -> Bool {
        guard let previous = latestSignal ?? (alert.effectiveVerdict == .nothing ? newest : nil) else {
            return false
        }
        return alert.ts.timeIntervalSince(previous.ts) <= ThreatStatus.signalLifetime
            && (previous.effectiveVerdict != .clear || alert.effectiveVerdict == .clear)
    }
}
