import SwiftUI

struct SetupProblemsSection: View {
    @Environment(AppModel.self) private var model

    private var problems: [SetupProblem] {
        SetupProblem.all(
            access: model.notificationAccess,
            registration: model.registrationState
        )
    }

    var body: some View {
        if !problems.isEmpty {
            Section {
                ForEach(problems, id: \.self, content: row)
            }
        }
    }

    private func row(for problem: SetupProblem) -> some View {
        Label {
            VStack(alignment: .leading, spacing: 4) {
                Text(problem.title)
                Text(problem.explanation)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                fix(for: problem)
                    .buttonStyle(.borderless)
                    .padding(.top, 4)
            }
        } icon: {
            Image(systemName: problem.symbol)
                .foregroundStyle(.orange)
                .accessibilityHidden(true)
        }
    }

    @ViewBuilder
    private func fix(for problem: SetupProblem) -> some View {
        switch problem {
        case .notifications:
            AllowNotificationsButton(title: tr("Увімкнути"))
        case .notRegistered:
            RetryButton(isBusy: model.isRegistering) {
                model.registerForPushes()
            }
        }
    }
}

#Preview {
    Form {
        SetupProblemsSection()
    }
    .environment(AppModel.shared)
}
