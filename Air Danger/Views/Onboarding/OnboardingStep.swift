enum OnboardingStep: Equatable {
    case welcome
    case requesting
    case restricted(NotificationIssue)

    init?(access: NotificationAccess) {
        // Still undetermined means iOS could not ask: the welcome step would trap the user, this one has a way out.
        guard let issue = NotificationIssue(access: access) else { return nil }
        self = .restricted(issue)
    }

    var issue: NotificationIssue? {
        if case .restricted(let issue) = self { issue } else { nil }
    }
}
