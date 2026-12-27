import SwiftUI

struct OnboardingBar: View {
    let step: OnboardingStep
    let onContinue: () -> Void
    let onOpenSettings: () -> Void
    let onSkip: () -> Void

    var body: some View {
        VStack(spacing: 14) {
            UnofficialSourceBanner()
            if let issue = step.issue {
                PrimaryActionButton(title: tr("Відкрити параметри"), action: onOpenSettings)
                Button(action: onSkip) {
                    Text(issue.skipTitle)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .contentShape(.rect)
                }
            } else {
                PrimaryActionButton(
                    title: tr("Увімкнути сповіщення"),
                    isBusy: step == .requesting,
                    action: onContinue
                )
                Text(tr("Окремо попросимо дозвіл на критичні сповіщення, щоб сигнал про пуск пролунав навіть у беззвучному режимі."))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 8)
                    .frame(minHeight: 44)
            }
        }
    }
}

#Preview {
    VStack(spacing: 32) {
        OnboardingBar(step: .requesting, onContinue: {}, onOpenSettings: {}, onSkip: {})
        OnboardingBar(step: .restricted(.criticalAlertsOff), onContinue: {}, onOpenSettings: {}, onSkip: {})
    }
    .padding()
}
