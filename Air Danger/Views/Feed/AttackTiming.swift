import Foundation

enum AttackTiming: Equatable {
    case moment(Date)
    case ongoing(since: Date)
    case finished(from: Date, to: Date)
    case noThreat(at: Date)

    init(of attack: Attack, now: Date) {
        let start = attack.oldest.ts
        let end = attack.latestSignal?.ts ?? start
        if !attack.hasThreat {
            self = .noThreat(at: start)
        } else if attack.isOngoing(at: now) {
            self = .ongoing(since: start)
        } else if end.timeIntervalSince(start) < 60 {
            self = .moment(start)
        } else {
            self = .finished(from: start, to: end)
        }
    }

    var range: String {
        switch self {
        case .moment(let date), .noThreat(let date):
            KyivTime.time(of: date)
        case .ongoing(let start):
            tr("з \(KyivTime.time(of: start))")
        case .finished(let start, let end):
            "\(KyivTime.time(of: start)) – \(KyivTime.time(of: end))"
        }
    }

    var duration: String? {
        guard case .finished(let start, let end) = self else { return nil }
        return KyivTime.duration(from: start, to: end)
    }

    var spokenText: String {
        switch self {
        case .moment(let date):
            tr("Загроза о \(KyivTime.time(of: date))")
        case .ongoing(let start):
            tr("Загроза з \(KyivTime.time(of: start))")
        case .finished(let start, let end):
            tr("Загроза з \(KyivTime.time(of: start)) до \(KyivTime.time(of: end)), \(KyivTime.spokenDuration(from: start, to: end))")
        case .noThreat(let date):
            KyivTime.time(of: date)
        }
    }
}
