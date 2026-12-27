import Foundation

enum NotificationIssue {
    case notificationsOff
    case criticalAlertsOff

    init?(access: NotificationAccess) {
        switch access {
        case .full: return nil
        case .withoutCritical: self = .criticalAlertsOff
        case .denied, .undetermined: self = .notificationsOff
        }
    }

    var symbol: String {
        switch self {
        case .notificationsOff: "bell.slash.fill"
        case .criticalAlertsOff: "speaker.slash.fill"
        }
    }

    var title: String {
        switch self {
        case .notificationsOff: tr("Сповіщення вимкнені")
        case .criticalAlertsOff: tr("Критичні сповіщення вимкнені")
        }
    }

    var explanation: String {
        switch self {
        case .notificationsOff: tr("Без дозволу застосунок не попередить про пуск.")
        case .criticalAlertsOff: tr("У беззвучному режимі сигнал про пуск не пролунає.")
        }
    }

    var skipTitle: String {
        switch self {
        case .notificationsOff: tr("Не зараз")
        case .criticalAlertsOff: tr("Продовжити без них")
        }
    }
}
