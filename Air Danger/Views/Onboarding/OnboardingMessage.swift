import SwiftUI

struct OnboardingMessage: View {
    let issue: NotificationIssue?

    @AccessibilityFocusState private var isTitleFocused: Bool

    var body: some View {
        VStack(spacing: 10) {
            title
                .accessibilityAddTraits(.isHeader)
                .accessibilityFocused($isTitleFocused)
            Text(issue?.explanation ?? promise)
                .font(.callout)
                .foregroundStyle(.secondary)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: 310)
        .onAppear { isTitleFocused = true }
    }

    private var title: Text {
        if let issue {
            Text(issue.title).font(.title2.bold())
        } else {
            Text(verbatim: "Air Danger").font(.largeTitle.bold())
        }
    }

    private var promise: String {
        tr("Розпізнає балістичні загрози для Києва в повідомленнях моніторингових каналів і сповіщає за лічені секунди.")
    }
}

#Preview {
    VStack(spacing: 48) {
        OnboardingMessage(issue: nil)
        OnboardingMessage(issue: .criticalAlertsOff)
    }
}
