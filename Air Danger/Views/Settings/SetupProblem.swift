import Foundation

enum SetupProblem: Hashable {
    case notifications(NotificationIssue)
    case notRegistered

    static func all(access: NotificationAccess, registration: DeviceRegistrationState) -> [SetupProblem] {
        var problems: [SetupProblem] = []
        if let issue = NotificationIssue(access: access) {
            problems.append(.notifications(issue))
        }
        if registration == .failed {
            problems.append(.notRegistered)
        }
        return problems
    }

    var symbol: String {
        switch self {
        case .notifications(let issue): issue.symbol
        case .notRegistered: "iphone.slash"
        }
    }

    var title: String {
        switch self {
        case .notifications(let issue): issue.title
        case .notRegistered: tr("Пристрій ще не зареєстрований")
        }
    }

    var explanation: String {
        switch self {
        case .notifications(let issue): issue.explanation
        case .notRegistered: tr("Сповіщення про загрозу на нього не надійдуть.")
        }
    }
}
