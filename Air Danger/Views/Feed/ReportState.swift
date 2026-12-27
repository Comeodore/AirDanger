import Foundation

enum ReportState: Equatable {
    case open
    case sending
    case reported(Verdict)
    case corrected(Verdict)
    case confirmed

    init(alert: ThreatAlert, mark: Verdict?, isPending: Bool) {
        if let review = alert.review {
            self = review == alert.verdict ? .confirmed : .corrected(review)
        } else if isPending {
            self = .sending
        } else if let mark {
            self = .reported(mark)
        } else {
            self = .open
        }
    }

    var note: String? {
        switch self {
        case .open, .sending, .confirmed: nil
        case .reported(let verdict): tr("Ви вказали: \(verdict.level.titleInSentence)")
        case .corrected(let verdict): tr("Виправлено після перевірки: \(verdict.level.titleInSentence)")
        }
    }
}

private extension ThreatLevel {
    var titleInSentence: String {
        title.prefix(1).lowercased(with: AppLanguage.current.locale) + title.dropFirst()
    }
}

extension AppModel {
    func reportState(of alert: ThreatAlert) -> ReportState {
        ReportState(alert: alert, mark: marks[alert.id], isPending: pendingMarks.contains(alert.id))
    }
}
