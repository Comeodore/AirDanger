import SwiftUI

struct OnboardingView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL
    @State private var step = OnboardingStep.welcome
    @State private var hasFullAccess = false

    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(spacing: 22) {
                    ShieldMark()
                    OnboardingMessage(issue: step.issue)
                        .id(step.issue)
                        .transition(.opacity)
                }
                .padding(.bottom, 24)
                .onboardingColumn()
                .frame(minHeight: proxy.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .bottomBar {
            OnboardingBar(
                step: step,
                onContinue: requestAccess,
                onOpenSettings: { openURL(.notificationSettings) },
                onSkip: model.completeOnboarding
            )
            .onboardingColumn()
        }
        .background(Color(.systemGroupedBackground))
        .motion(Motion.fade, value: step)
        .sensoryFeedback(.success, trigger: hasFullAccess)
        .onChange(of: hasFullAccess) { model.completeOnboarding() }
        .task(id: scenePhase) {
            guard scenePhase == .active, step.issue != nil else { return }
            await model.refreshNotificationStatus()
            advance(after: model.notificationAccess)
        }
    }

    private func requestAccess() {
        guard step == .welcome else { return }
        step = .requesting
        Task { advance(after: await model.requestNotificationAccess()) }
    }

    private func advance(after access: NotificationAccess) {
        if let next = OnboardingStep(access: access) {
            step = next
        } else {
            hasFullAccess = true
        }
    }
}

private extension View {
    func onboardingColumn() -> some View {
        padding(.horizontal, 16)
            .frame(maxWidth: 480)
            .frame(maxWidth: .infinity)
    }
}

#Preview {
    OnboardingView()
        .environment(AppModel.shared)
}
